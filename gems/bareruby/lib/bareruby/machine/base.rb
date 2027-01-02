# frozen_string_literal: true

module BareRuby
  module Machine
    class Base
      def adapters
        raise NotImplementedError, "#{self.class} must define adapters"
      end
    end
  end
end
