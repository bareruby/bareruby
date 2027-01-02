# frozen_string_literal: true

require "bareruby/machine/host_adapter"

RSpec.describe BareRuby::Machine::HostAdapter do
  describe "#simulator?" do
    subject { described_class.new(machine:, binding:).simulator? }

    let(:machine) { Object.new }
    let(:binding) { Object.new }

    it { is_expected.to be(true) }
  end
end
