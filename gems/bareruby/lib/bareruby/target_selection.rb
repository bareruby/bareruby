# frozen_string_literal: true

require_relative "target_file"

module BareRuby
  class TargetSelection
    def initialize(targets)
      @targets = targets
    end

    def select(names)
      targets_by_name = @targets.to_h { |target| [target["name"], target] }
      check_names(names.uniq, targets_by_name.keys)
      targets_by_name.values_at(*names.uniq)
    end

    private

    def check_names(names, registered_names)
      unknown_names = names - registered_names
      return if unknown_names.empty?

      raise Error, <<~TEXT.chomp
        targets not found in #{TargetFile::PATH}: #{unknown_names.join(", ")}
        Registered targets: #{registered_names.join(", ")}
      TEXT
    end
  end
end
