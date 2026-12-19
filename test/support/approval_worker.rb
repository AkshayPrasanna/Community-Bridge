# frozen_string_literal: true

# Run as its own process by concurrency_test.rb, the way each stdio client runs its own server.
# Connects, says "ready", waits for a line on stdin, approves one request and reports the outcome.
require "bundler/setup"
require "community_bridge"
require "json"

db_path, identity, request_id = ARGV
CommunityBridge::DB.connect(db_path)
service = CommunityBridge::Service.new(CommunityBridge::Actor.resolve(identity))

$stdout.puts "ready"
$stdout.flush
$stdin.gets

started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
outcome =
  begin
    service.approve_request(request_id: request_id)[:replayed] ? "replayed" : "approved"
  rescue CommunityBridge::Failure => e
    e.code
  rescue StandardError => e
    e.class.name
  end

$stdout.puts JSON.generate(started: started, outcome: outcome)
