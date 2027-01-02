# frozen_string_literal: true

require "bareruby/machine/adapter"

RSpec.describe BareRuby::Machine::Adapter do
  let(:machine) { Object.new }
  let(:binding) { Object.new }

  describe "#machine" do
    subject { described_class.new(machine:, binding:).machine }

    it { is_expected.to equal(machine) }
  end

  describe "#binding" do
    subject { described_class.new(machine:, binding:).binding }

    it { is_expected.to equal(binding) }
  end

  describe "#simulator?" do
    subject { described_class.new(machine:, binding:).simulator? }

    it { is_expected.to be(false) }
  end

  describe "#install_tools" do
    subject { adapter.install_tools }

    let(:adapter) { described_class.new(machine:, binding:) }

    before { allow(binding).to receive(:install_tools) { |receiver| receiver } }

    it { is_expected.to equal(adapter) }
  end

  describe "#cxx_command" do
    subject { adapter.cxx_command }

    let(:adapter) { described_class.new(machine:, binding:) }

    before { allow(binding).to receive(:cxx_command) { |receiver| receiver } }

    it { is_expected.to equal(adapter) }
  end

  describe "#build" do
    subject { adapter.build(work_directory: "/blink/build") }

    let(:adapter) { described_class.new(machine:, binding:) }

    before { allow(binding).to receive(:build) { |*arguments, **options| [*arguments, options] } }

    it { is_expected.to match([adapter, { work_directory: "/blink/build" }]) }
  end
end
