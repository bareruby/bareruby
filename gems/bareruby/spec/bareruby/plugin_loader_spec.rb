# frozen_string_literal: true

require "bareruby/plugin_loader"

RSpec.describe BareRuby::PluginLoader do
  describe "#load" do
    subject(:plugin) { described_class.new(kind).load(value) }

    context "with the host machine" do
      let(:kind) { :machine }
      let(:value) { "host" }

      it { is_expected.to be_an_instance_of(BareRuby::Machine::Host) }
    end
  end
end
