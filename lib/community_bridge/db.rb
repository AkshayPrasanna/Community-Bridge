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

    # Rebuilds the tables from the schema and seed data. It keeps the same file, so running servers see
    # the new data, and uses one transaction, so they never see it half built.
    def self.reset!(path = self.path)
      ActiveRecord::Base.remove_connection
      open_connection(path)
      ActiveRecord::Schema.verbose = false

      ActiveRecord::Base.transaction do
        drop_tables
        load File.join(ROOT, "db", "schema.rb")
        load File.join(ROOT, "db", "seeds.rb")
      end
    end

    # Newest first: schema.rb creates each table before any table that points at it.
    def self.drop_tables
      connection = ActiveRecord::Base.lease_connection
      names = connection.select_values(<<~SQL)
        SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY rowid DESC
      SQL
      names.each { |name| connection.drop_table(name) }
    end

    # ActiveRecord starts SQLite transactions with BEGIN IMMEDIATE, so a transaction holds the
    # write lock from its first statement. Other processes wait up to LOCK_WAIT_MS for it.
    def self.open_connection(path)
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: path, timeout: LOCK_WAIT_MS)
    end
    private_class_method :drop_tables, :open_connection
  end
end
