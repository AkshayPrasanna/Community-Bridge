# frozen_string_literal: true

module CommunityBridge
  # The read actions. Service includes this and supplies allow!, own and find.
  module Queries
    def list_participants
      allow!(:list_participants)
      { participants: own(Participant).order(:name).map { |p| { id: p.id, name: p.name } } }
    end

    def list_funds
      allow!(:list_funds)
      { funds: own(Fund).order(:name).map { |f| { id: f.id, name: f.name } } }
    end

    def get_request(request_id:)
      Input.id!(request_id, "request_id")
      allow!(:get_request)
      { request: Present.request(find(AssistanceRequest, request_id)) }
    end

    def list_requests(status: nil)
      Input.status!(status)
      allow!(:list_requests)
      requests = own(AssistanceRequest).order(:created_at, :id)
      requests = requests.where(status: status) if status
      { requests: requests.map { |record| Present.request(record) } }
    end

    def get_funding_summary(fund_id: nil)
      Input.id!(fund_id, "fund_id") unless fund_id.nil?
      allow!(:get_funding_summary)
      funds = fund_id ? [find(Fund, fund_id)] : own(Fund).order(:name).to_a
      { funds: funds.map { |fund| Present.fund(fund) }, totals: Present.balance(funds) }
    end
  end
end
