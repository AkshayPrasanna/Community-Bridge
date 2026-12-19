# frozen_string_literal: true

require "json"
require "json_schemer" # mcp loads this lazily; it must be loaded to be configured below
require "mcp"
require "community_bridge"
require_relative "schemas"
require_relative "tools"

# A pattern must match the whole value (SPEC §5). By default the validator reads ^ and $ the Ruby way,
# as line breaks, so "300.00\nanything" would pass.
JSONSchemer.configure { |config| config.regexp_resolver = "ecma" }

module CommunityBridge
  VERSION = "1.0.0"

  # The MCP server for one caller. Everything it writes besides the protocol goes to stderr.
  class MCPServer < ::MCP::Server
    def self.for(actor)
      new(
        name: "community-bridge", version: VERSION, capabilities: { tools: {} },
        tools: Tools::ALL.map { |name, spec| build_tool(name, spec, actor) },
        configuration: ::MCP::Configuration.new(
          validate_tool_call_results: true,
          exception_reporter: ->(error, _) { warn "community-bridge: #{error.class}: #{error.message}" }
        )
      )
    end

    def self.build_tool(name, spec, actor)
      service = Service.new(actor)
      ::MCP::Tool.define(
        name: name.to_s, description: spec[:description], annotations: spec[:annotations],
        input_schema: spec[:input], output_schema: spec[:output]
      ) do |**arguments|
        # The SDK adds server_context to any block that takes keywords; the service doesn't want it.
        MCPServer.run(name, actor) { service.public_send(name, **arguments.except(:server_context)) }
      end
    end

    # Turns a service result or refusal into a tool result, and logs who did what (never the arguments).
    def self.run(name, actor)
      data = yield
      log(actor, name, "ok")
      ::MCP::Tool::Response.new([{ type: "text", text: JSON.generate(data) }], structured_content: data)
    rescue Failure => e
      log(actor, name, e.code)
      failure(e.code, e.message)
    rescue StandardError => e
      log(actor, name, "INTERNAL #{e.class}: #{e.message}")
      failure("INTERNAL", "Unexpected error. The details are in the server log.")
    end

    # The single error shape of SPEC §5. No structured content, so clients don't check it against
    # the success schema.
    def self.failure(code, message)
      text = JSON.generate(code: code, message: message)
      ::MCP::Tool::Response.new([{ type: "text", text: text }], error: true)
    end

    def self.log(actor, name, outcome)
      warn "community-bridge: #{actor.id} #{name} #{outcome}"
    end
    private_class_method :build_tool, :log

    private

    # The SDK answers missing, mistyped or unexpected arguments with plain text. This overrides its
    # private method so they use the same shape (DECISIONS D-10). AC-14 in mcp_e2e_test covers it,
    # so an SDK upgrade that renames the method fails a test.
    def error_tool_response(text)
      MCPServer.failure("VALIDATION_ERROR", text).to_h
    end
  end
end
