# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::Dumper do
  describe "#dump" do
    subject { described_class.new(root).dump }

    context "with a program whose types InferTypes decided" do
      around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

      before { File.write("main.rb", "a = 2_147_483_647\n") }

      let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
      let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
      let(:root) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result.root }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: root}
        programs:
        - node: {kind: program, line: 1, fields: {path: {string: main.rb}}}
          scope:
          - node: {kind: scope, line: 1}
            variables:
            - node: {kind: variable_definition, fields: {name: self, type: Object}}
            - node: {kind: variable_definition, id: 1, fields: {name: a, type: Int32}}
            body:
            - node: {kind: write, line: 1}
              target:
              - node: {kind: local_variable_target, line: 1, fields: {variable: {ref: 1}}}
              value:
              - node: {kind: integer, line: 1, fields: {value: 2147483647}}
      YAML

      it { is_expected.to eq(expected_text) }
    end
  end
end
