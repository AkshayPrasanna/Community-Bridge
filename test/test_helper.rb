# frozen_string_literal: true

require "bundler/setup"
require "minitest/autorun"
require "tmpdir"
require "community_bridge"

# Gives each test its own freshly seeded database file. Nothing is mocked.
module SeededDatabase
  def setup
    super
    @db_dir = Dir.mktmpdir("community-bridge-test")
    @db_path = File.join(@db_dir, "test.sqlite3")
    CommunityBridge::DB.reset!(@db_path)
  end

  def teardown
    ActiveRecord::Base.remove_connection
    FileUtils.remove_entry(@db_dir)
    super
  end
end
