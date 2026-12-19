# frozen_string_literal: true

require "json"
require "open3"
require "rbconfig"

# A bare JSON-RPC session with a real bin/server process, so tests see exactly what crosses the wire.
class McpSession
  SERVER = File.join(CommunityBridge::ROOT, "bin", "server")
  REPLY_SECONDS = 30

  attr_reader :stdout_lines, :server_info

  def initialize(identity, db_path)
    env = { "CB_IDENTITY" => identity, "CB_DATABASE" => db_path }
    @stdin, @stdout, @stderr, @process = Open3.popen3(env, RbConfig.ruby, SERVER)
    @log = Thread.new { @stderr.read }
    @stdout_lines = []
    @last_id = 0
    @server_info = request("initialize", protocolVersion: "2025-11-25", capabilities: {},
                                         clientInfo: { name: "test", version: "0" })
    write(method: "notifications/initialized")
  end

  # Sends a request without waiting for the reply.
  def send_request(method, **params)
    @last_id += 1
    write(id: @last_id, method: method, params: params)
  end

  def read_reply
    raise "no reply from server" unless @stdout.wait_readable(REPLY_SECONDS)

    line = @stdout.gets or raise "server closed the connection"
    @stdout_lines << line
    JSON.parse(line)
  end

  def request(method, **params)
    send_request(method, **params)
    read_reply.fetch("result")
  end

  def call(name, **arguments)
    request("tools/call", name: name, arguments: arguments)
  end

  # True while nothing has come back yet.
  def waiting?
    @stdout.wait_readable(0).nil?
  end

  # Closes the server's input and returns everything it wrote to stderr.
  def close
    return @log.value if @stdin.closed?

    @stdin.close
    @stdout_lines.concat(@stdout.readlines)
    @process.value
    @log.value
  end

  private

  def write(message)
    @stdin.puts(JSON.generate({ jsonrpc: "2.0", **message }))
  end
end
