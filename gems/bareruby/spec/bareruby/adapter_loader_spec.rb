# frozen_string_literal: true

require "bareruby/adapter_loader"

RSpec.describe BareRuby::AdapterLoader do
  describe "#load" do
    subject(:adapter) { described_class.new.load(target) }

    context "with a target of the host machine" do
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      it { is_expected.to be_an_instance_of(BareRuby::Machine::HostAdapter) }
      it { expect(adapter.machine).to be_an_instance_of(BareRuby::Machine::Host) }
      it { expect(adapter.binding).to be_an_instance_of(BareRuby::Binding::Host) }
    end
  end
end
