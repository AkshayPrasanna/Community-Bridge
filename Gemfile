# frozen_string_literal: true

source "https://rubygems.org"

ruby ">= 3.3.0"

gem "activerecord", "8.1.4.1" # models and transactions
gem "mcp", "1.14.0"           # official MCP Ruby SDK
gem "sqlite3", "2.10.2"       # local storage

gem "rake", "13.4.2" # db:reset and test tasks

group :development, :test do
  gem "minitest", "6.1.0"
  gem "rubocop", "1.93.0", require: false
end
