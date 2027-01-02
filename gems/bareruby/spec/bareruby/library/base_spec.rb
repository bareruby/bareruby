# frozen_string_literal: true

require "bareruby/library/base"

RSpec.describe BareRuby::Library::Base do
  describe ".new" do
    subject { plugin_class.new }

    context "with a class that inherits from it" do
      let(:plugin_class) { Class.new(described_class) }

      it { is_expected.to be_a(described_class) }
    end
  end
end
