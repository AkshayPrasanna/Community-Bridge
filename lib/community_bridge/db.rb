# frozen_string_literal: true

module CommunityBridge
  module DB
    class NotSetUp < StandardError; end

    LOCK_WAIT_MS = 5_000

    def self.path
      ENV.fetch("CB_DATABASE") { File.join(ROOT, "db", "community_bridge.sqlite3") }
    end

    # For normal startup: opens an existing database and never creates one.
    def self.connect(path = self.path)
      raise NotSetUp, "No database at #{path}. Run: bundle exec rake db:reset" unless File.exist?(path)

      open_connection(path)
    end

    # Deletes the database, then rebuilds it from the schema and seed data.
    def self.reset!(path = self.path)
      ActiveRecord::Base.remove_connection
      ["", "-wal", "-shm"].each { |suffix| FileUtils.rm_f("#{path}#{suffix}") }

      open_connection(path)
      ActiveRecord::Schema.verbose = false
      load File.join(ROOT, "db", "schema.rb")
      load File.join(ROOT, "db", "seeds.rb")
    end

    # ActiveRecord starts SQLite transactions with BEGIN IMMEDIATE, so a transaction holds the
    # write lock from its first statement. Other processes wait up to LOCK_WAIT_MS for it.
    def self.open_connection(path)
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: path, timeout: LOCK_WAIT_MS)
    end
    private_class_method :open_connection
  end
end
