# frozen_string_literal: true

# Synthetic data for two nonprofits (SPEC §7). All names are made up.
# Fund amounts are in cents: 10_000_00 is $10,000.00.
nonprofits = [
  {
    id: "np_bridge", name: "Community Bridge", staff_prefix: "bridge",
    participants: { "p_bridge_ana" => "Ana Rivera", "p_bridge_ben" => "Ben Okafor" },
    funds: {
      "f_bridge_general" => ["Emergency Assistance", 10_000_00],
      "f_bridge_transport" => ["Transportation", 500_00]
    }
  },
  {
    id: "np_northside", name: "Northside Relief", staff_prefix: "northside",
    participants: { "p_north_carla" => "Carla Mendes", "p_north_dev" => "Dev Patel" },
    funds: {
      "f_north_housing" => ["Housing Stability", 10_000_00],
      "f_north_utility" => ["Utility Help", 750_00]
    }
  }
]

roles = { "caseworker" => "case_worker", "manager" => "program_manager", "finance" => "finance" }

ActiveRecord::Base.transaction do
  nonprofits.each do |org|
    CommunityBridge::Nonprofit.create!(id: org[:id], name: org[:name])

    roles.each do |suffix, role|
      CommunityBridge::StaffMember.create!(
        id: "#{org[:staff_prefix]}-#{suffix}", nonprofit_id: org[:id],
        name: "#{org[:name]} #{role.tr('_', ' ')}", role: role
      )
    end

    org[:participants].each do |id, name|
      CommunityBridge::Participant.create!(id: id, nonprofit_id: org[:id], name: name)
    end

    org[:funds].each do |id, (name, allocation_cents)|
      CommunityBridge::Fund.create!(id: id, nonprofit_id: org[:id], name: name,
                                    allocation_cents: allocation_cents)
    end
  end
end
