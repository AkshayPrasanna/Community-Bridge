# frozen_string_literal: true

require "active_record"
require "fileutils"

module CommunityBridge
  ROOT = File.expand_path("..", __dir__)
end

require_relative "community_bridge/db"
require_relative "community_bridge/models"
