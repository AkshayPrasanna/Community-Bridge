# frozen_string_literal: true

require "test_helper"
require "support/mcp_session"
require "mcp"

# End to end: real bin/server processes, driven through the SDK's MCP client and through raw JSON-RPC.
class McpE2eTest < Minitest::Test
  include SeededDatabase
  include ServiceCalls

  TOOL_NAMES = %w[approve_request create_request get_funding_summary get_request list_funds
                  list_participants list_requests record_payment reject_request].freeze

  def teardown
    @transports&.each(&:close)
    @sessions&.each(&:close)
    super
  end

  def test_ac16_tools_are_discoverable_with_both_schemas_and_no_way_to_edit_a_request
    tools = client("bridge-caseworker").tools

    assert_equal TOOL_NAMES, tools.map(&:name).sort # AC-10: nothing edits or deletes
    tools.each do |tool|
      assert_equal false, tool.input_schema["additionalProperties"], tool.name
      assert tool.output_schema, tool.name
      refute_empty tool.description, tool.name
    end
  end

  def test_ac1_the_whole_workflow_through_mcp
    caseworker = client("bridge-caseworker")
    manager = client("bridge-manager")
    finance = client("bridge-finance")
    participant = ok(caseworker, "list_participants")["participants"].first
    fund = ok(caseworker, "list_funds")["funds"].first

    created = ok(caseworker, "create_request", **request_fields(participant_id: participant["id"],
                                                                fund_id: fund["id"]))
    id = created.dig("request", "id")
    assert_equal %w[0.00 0.00 10000.00], summary(finance, fund["id"])

    ok(manager, "approve_request", request_id: id)
    assert_equal %w[300.00 0.00 9700.00], summary(finance, fund["id"])

    ok(finance, "record_payment", request_id: id, payment_reference: "CHK-1001")
    assert_equal %w[0.00 300.00 9700.00], summary(finance, fund["id"])
    assert_equal "paid", ok(caseworker, "get_request", request_id: id).dig("request", "status")
    assert_equal([id], ok(manager, "list_requests", status: "paid")["requests"].map { |r| r["id"] })
  end

  def test_ac14_missing_mistyped_and_unexpected_arguments_use_the_one_error_shape
    caseworker = client("bridge-caseworker")
    before = snapshot
    good = request_fields

    [good.merge(nonprofit_id: "np_northside"), good.except(:amount), good.merge(amount: 300),
     good.merge(amount: "300.00\nanything"), good.merge(amount: "0.00"),
     good.merge(idempotency_key: "short"), good.merge(purpose: "   ")].each do |arguments|
      refused(caseworker, "VALIDATION_ERROR", "create_request", **arguments)
    end
    refused(caseworker, "VALIDATION_ERROR", "list_requests", status: "cancelled")
    refused(caseworker, "VALIDATION_ERROR", "get_request")
    assert_equal before, snapshot
  end

  def test_business_refusals_reach_the_client_with_their_codes
    id = submit
    too_big = submit(fund_id: "f_bridge_transport", amount: "900.00")
    manager = client("bridge-manager")

    refused(client("bridge-caseworker"), "FORBIDDEN", "approve_request", request_id: id)
    refused(client("northside-manager"), "NOT_FOUND", "approve_request", request_id: id)
    refused(manager, "INSUFFICIENT_FUNDS", "approve_request", request_id: too_big)
    refused(client("bridge-finance"), "INVALID_STATE", "record_payment",
            request_id: id, payment_reference: "CHK-1")
    ok(manager, "reject_request", request_id: id)
    refused(manager, "INVALID_STATE", "approve_request", request_id: id)
  end

  def test_an_unexpected_failure_says_nothing_internal_and_is_logged
    server = session("bridge-finance")
    ActiveRecord::Base.lease_connection.execute("DROP TABLE assistance_requests")

    result = server.call("list_requests")

    assert result["isError"]
    body = JSON.parse(result.dig("content", 0, "text"))
    assert_equal "INTERNAL", body["code"]
    refute_includes body["message"], "assistance_requests"
    assert_includes server.close, "Could not find table 'assistance_requests'"
  end

  def test_ac16_stdout_carries_only_json_rpc_and_the_log_goes_to_stderr
    server = session("bridge-manager")
    listed = server.request("tools/list")["tools"].to_h { |t| [t["name"], t["annotations"]] }
    server.call("get_funding_summary")
    server.call("approve_request", request_id: "req_missing")
    server.call("approve_request", surprise: true)
    log = server.close

    assert_equal({ "tools" => {} }, server.server_info["capabilities"])
    assert_equal [true, false], listed["list_funds"].values_at("readOnlyHint", "destructiveHint")
    assert_equal [false, true], listed["approve_request"].values_at("readOnlyHint", "destructiveHint")
    assert_equal 5, server.stdout_lines.size
    server.stdout_lines.each { |line| assert_equal "2.0", JSON.parse(line)["jsonrpc"] }
    assert_includes log, "bridge-manager approve_request NOT_FOUND"
  end

  def test_ac13_a_missing_or_unknown_identity_stops_the_server
    [nil, "", "nobody"].each do |identity|
      out, err, status = run_server("CB_IDENTITY" => identity, "CB_DATABASE" => @db_path)

      assert_equal 1, status.exitstatus, identity.inspect
      assert_includes err, "identity", identity.inspect
      assert_empty out, identity.inspect
    end
  end

  def test_the_server_never_creates_a_database
    missing = File.join(@db_dir, "missing.sqlite3")

    out, err, status = run_server("CB_IDENTITY" => "bridge-manager", "CB_DATABASE" => missing)

    assert_equal [1, ""], [status.exitstatus, out]
    assert_includes err, "rake db:reset"
    refute_path_exists missing
  end

  def test_ac17_data_survives_a_server_restart_and_reset_restores_the_seed
    first = session("bridge-caseworker")
    id = first.call("create_request", **request_fields).dig("structuredContent", "request", "id")
    first.close

    second = session("bridge-caseworker")
    assert_equal id, second.call("get_request", request_id: id).dig("structuredContent", "request", "id")
    second.close

    CommunityBridge::DB.reset!(@db_path)
    third = session("bridge-caseworker")
    assert_empty third.call("list_requests").dig("structuredContent", "requests")
  end

  def test_ac17_a_server_left_running_through_a_reset_works_on_the_new_data
    running = session("bridge-caseworker")
    running.call("create_request", **request_fields)

    CommunityBridge::DB.reset!(@db_path)

    assert_empty running.call("list_requests").dig("structuredContent", "requests")
    id = running.call("create_request", **request_fields).dig("structuredContent", "request", "id")
    listed = session("bridge-finance").call("list_requests").dig("structuredContent", "requests")
    assert_equal([id], listed.map { |request| request["id"] })
  end

  private

  # The SDK's own client, launched the way an MCP client configuration would: identity in the env.
  def client(identity)
    transport = MCP::Client::Stdio.new(
      command: RbConfig.ruby, args: [McpSession::SERVER], read_timeout: McpSession::REPLY_SECONDS,
      env: { "CB_IDENTITY" => identity, "CB_DATABASE" => @db_path }
    )
    (@transports ||= []) << transport
    MCP::Client.new(transport: transport).tap(&:connect)
  end

  def session(identity)
    McpSession.new(identity, @db_path).tap { |server| (@sessions ||= []) << server }
  end

  def run_server(env)
    Open3.capture3(env, RbConfig.ruby, McpSession::SERVER, stdin_data: "")
  end

  def ok(client, name, **arguments)
    result = client.call_tool(name: name, arguments: arguments).fetch("result")

    refute result["isError"], result.dig("content", 0, "text")
    result.fetch("structuredContent")
  end

  def refused(client, code, name, **arguments)
    result = client.call_tool(name: name, arguments: arguments).fetch("result")

    assert result["isError"], "expected #{code} from #{name}"
    refute result.key?("structuredContent")
    body = JSON.parse(result.dig("content", 0, "text"))
    assert_equal %w[code message], body.keys
    assert_equal code, body["code"], body["message"]
  end

  def summary(client, fund_id)
    ok(client, "get_funding_summary", fund_id: fund_id)["funds"].first.values_at("committed", "paid",
                                                                                 "available")
  end
end
