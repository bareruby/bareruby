# frozen_string_literal: true

require "bareruby/binding/host"

RSpec.describe BareRuby::Binding::Host do
  describe "#cxx_command" do
    subject { described_class.new.cxx_command(Object.new) }

    it { is_expected.to match(["g++"]) }
  end
end
