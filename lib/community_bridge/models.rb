# frozen_string_literal: true

module CommunityBridge
  class Nonprofit < ActiveRecord::Base; end

  class StaffMember < ActiveRecord::Base; end

  class Participant < ActiveRecord::Base; end

  class Fund < ActiveRecord::Base
    def available_cents
      allocation_cents - committed_cents - paid_cents
    end
  end

  class AssistanceRequest < ActiveRecord::Base; end
end
