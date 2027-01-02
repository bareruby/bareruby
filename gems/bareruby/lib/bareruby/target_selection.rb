# frozen_string_literal: true

module BareRuby
  class TargetSelection
    def initialize(targets)
      @targets = targets
    end

    def select(names)
      targets_by_name = @targets.to_h { |target| [target["name"], target] }
      targets_by_name.values_at(*names.uniq)
    end
  end
end
