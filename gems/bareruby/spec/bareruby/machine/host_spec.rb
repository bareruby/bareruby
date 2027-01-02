# frozen_string_literal: true

require "bareruby/machine/host"

RSpec.describe BareRuby::Machine::Host do
  describe "#adapters" do
    subject { described_class.new.adapters }

    let(:host_adapter) { { class_name: "BareRuby::Machine::HostAdapter", require_path: "bareruby/machine/host_adapter" } }

    it { is_expected.to eq("host" => host_adapter) }
  end
end
