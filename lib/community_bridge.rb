# frozen_string_literal: true

require "active_record"
require "fileutils"
require "securerandom"
require "time"

module CommunityBridge
  ROOT = File.expand_path("..", __dir__)
end

require_relative "community_bridge/errors"
require_relative "community_bridge/db"
require_relative "community_bridge/models"
require_relative "community_bridge/money"
require_relative "community_bridge/input"
require_relative "community_bridge/policy"
require_relative "community_bridge/present"
require_relative "community_bridge/queries"
require_relative "community_bridge/service"
