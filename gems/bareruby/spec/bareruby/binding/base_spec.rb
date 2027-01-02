# frozen_string_literal: true

require "bareruby/binding/base"

RSpec.describe BareRuby::Binding::Base do
  let(:adapter) { Object.new }

  describe "#install_tools" do
    subject { described_class.new.install_tools(adapter) }

    it { is_expected.to be_nil }
  end

  describe "#cxx_command" do
    subject(:cxx_command) { described_class.new.cxx_command(adapter) }

    let(:expected_text) { "BareRuby::Binding::Base must define cxx_command" }

    it { expect { cxx_command }.to raise_error(NotImplementedError, expected_text) }
  end

  describe "#build" do
    subject(:build) { described_class.new.build(adapter, **directories, generated_sources: [], native_sources: []) }

    let(:directories) { { include_directory: "/blink/compile", work_directory: "/blink/build" } }

    it { expect { build }.to raise_error(NotImplementedError, "BareRuby::Binding::Base must define build") }
  end
end
