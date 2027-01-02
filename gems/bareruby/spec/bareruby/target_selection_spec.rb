# frozen_string_literal: true

require "bareruby/target_selection"

RSpec.describe BareRuby::TargetSelection do
  describe "#select" do
    subject(:select) { described_class.new([simulator, blink, sensor]).select(names) }

    let(:simulator) { { "name" => "simulator", "machine" => "host" } }
    let(:blink) { { "name" => "blink", "machine" => "example-board" } }
    let(:sensor) { { "name" => "sensor", "machine" => "example-board" } }

    context "with names in an order that differs from the order of the targets" do
      let(:names) { %w[sensor simulator] }

      it { is_expected.to match([sensor, simulator]) }
    end

    context "with the same name twice" do
      let(:names) { %w[blink simulator blink] }

      it { is_expected.to match([blink, simulator]) }
    end
  end
end
