# frozen_string_literal: true

require "bareruby/machine/base"

RSpec.describe BareRuby::Machine::Base do
  describe "#adapters" do
    subject(:adapters) { described_class.new.adapters }

    it { expect { adapters }.to raise_error(NotImplementedError, "BareRuby::Machine::Base must define adapters") }
  end
end
