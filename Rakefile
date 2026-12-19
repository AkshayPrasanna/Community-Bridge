# frozen_string_literal: true

require "rake/testtask"

namespace :db do
  desc "Delete the local database, recreate it and load the seed data"
  task :reset do
    require_relative "lib/community_bridge"
    CommunityBridge::DB.reset!
    puts "Database reset: #{CommunityBridge::DB.path}"
  end
end

Rake::TestTask.new(:test) do |t|
  t.libs << "test" << "lib"
  t.pattern = "test/**/*_test.rb"
  t.warning = false
end

task default: :test
