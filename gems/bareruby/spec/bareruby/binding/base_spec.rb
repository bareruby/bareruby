# frozen_string_literal: true

require "bareruby/binding/base"

RSpec.describe BareRuby::Binding::Base do
  describe "#install_tools" do
    subject { described_class.new.install_tools(Object.new) }

    it { is_expected.to be_nil }
  end
end
