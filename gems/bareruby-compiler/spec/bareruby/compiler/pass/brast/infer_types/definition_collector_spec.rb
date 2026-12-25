# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector do
  def method_names(owner) = definitions[owner][:methods].transform_values { it.map(&:name) }
  def method_kinds(owner) = definitions[owner][:methods].transform_values { it.map(&:kind) }

  describe "#collect" do
    subject(:definitions) { described_class.new(bareruby_ast.root).collect }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:class_entry) { { kind: :class, includes: [], methods: {}, constants: {} } }
    let(:singleton_entry) { { kind: :singleton_class, includes: [], methods: {}, constants: {} } }
    let(:object_constants) { { BasicObject: :BasicObject, Object: :Object } }

    context "with an empty source" do
      let(:source) { "" }

      it { is_expected.to be_empty }
    end

    context "with the definitions of BasicObject and Object" do
      let(:source) { prelude }

      let(:names) { %i[BasicObject Object] }
      let(:object) { class_entry.merge(includes: [:BasicObject], constants: object_constants) }

      it { expect(definitions.keys).to contain_exactly(*names, *names.map { :"#<Class:#{it}>" }) }
      it { expect(definitions[:BasicObject]).to eq(class_entry) }
      it { expect(definitions[:"#<Class:BasicObject>"]).to eq(singleton_entry.merge(includes: [:Class])) }
      it { expect(definitions[:Object]).to eq(object) }
      it { expect(definitions[:"#<Class:Object>"]).to eq(singleton_entry.merge(includes: [:"#<Class:BasicObject>"])) }
    end

    context "with a class and a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
        end
        module M
        end
      RUBY

      it { expect(definitions[:A]).to eq(class_entry.merge(includes: [:Object])) }
      it { expect(definitions[:"#<Class:A>"]).to eq(singleton_entry.merge(includes: [:"#<Class:Object>"])) }
      it { expect(definitions[:M]).to eq(class_entry.merge(kind: :module)) }
      it { expect(definitions[:"#<Class:M>"]).to eq(singleton_entry.merge(includes: [:Module])) }
      it { expect(definitions[:Object][:constants]).to eq(object_constants.merge(A: :A, M: :M)) }
    end

    context "with a class opened twice" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
        end
        class A
        end
      RUBY

      let(:names) { %i[BasicObject Object A] }

      it { expect(definitions.keys).to contain_exactly(*names, *names.map { :"#<Class:#{it}>" }) }
    end

    context "with a class in the body of a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          class C
          end
        end
      RUBY

      it { expect(definitions[:M][:constants]).to eq(C: :"M::C") }
      it { expect(definitions[:"M::C"]).to eq(class_entry.merge(includes: [:Object])) }
    end

    context "with a class whose name is qualified by a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        class M::C
        end
      RUBY

      it { expect(definitions[:M][:constants]).to eq(C: :"M::C") }
    end

    context "with a class from the top level with :: in the body of a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          class ::A
          end
        end
      RUBY

      it { expect(definitions[:Object][:constants]).to eq(object_constants.merge(M: :M, A: :A)) }
    end

    context "with a class in the body of an if" do
      let(:source) { <<~RUBY }
        #{prelude}
        if true
          class A
          end
        end
      RUBY

      it { expect(definitions).not_to include(:A) }
    end

    context "with methods of a class, its singleton class and the top level" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          def m
          end
          def self.s
          end
          class << self
            def t
            end
          end
        end
        def A.k
        end
        def top
        end
      RUBY

      it { expect(method_names(:A)).to eq(m: [:m]) }
      it { expect(method_names(:"#<Class:A>")).to eq(s: [:s], t: [:t], k: [:k]) }
      it { expect(method_names(:Object)).to eq(top: [:top]) }
    end

    context "with a method in the body of a method" do
      let(:source) { <<~RUBY }
        #{prelude}
        def m
          def n
          end
        end
      RUBY

      it { expect(definitions[:Object][:methods].keys).to eq([:m]) }
    end

    context "with a method defined twice" do
      let(:source) { <<~RUBY }
        #{prelude}
        def m
        end
        def m
        end
      RUBY

      it { expect(definitions[:Object][:methods][:m].map { it.span.start_line }).to eq([8]) }
    end

    context "with two native method definitions of the same name" do
      let(:source) { <<~RUBY }
        #{prelude}
        module K
          Primitive.native_def :p, function: :p_int, returns: nil, parameters: { value: Int }
          Primitive.native_def :p, function: :p_bool, returns: nil, parameters: { value: Bool }
        end
      RUBY

      it { expect(definitions[:K][:methods][:p].map(&:function)).to eq(%i[p_int p_bool]) }
    end

    context "with a native method definition, a method and a native method definition of the same name" do
      let(:source) { <<~RUBY }
        #{prelude}
        module K
          Primitive.native_def :p, function: :p_int, returns: nil, parameters: { value: Int }
          def p(value)
          end
          Primitive.native_def :p, function: :p_bool, returns: nil, parameters: { value: Bool }
        end
      RUBY

      it { expect(definitions[:K][:methods][:p].map(&:function)).to eq([:p_bool]) }
    end

    context "with a class with a superclass" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
        end
        class B < A
        end
      RUBY

      it { expect(definitions[:B][:includes]).to eq([:A]) }
      it { expect(definitions[:"#<Class:B>"][:includes]).to eq([:"#<Class:A>"]) }
    end

    context "with a class whose superclass is written when it is reopened after an include" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        class A
          include M
        end
        class A < Object
        end
      RUBY

      it { expect(definitions[:A][:includes]).to eq(%i[Object M]) }
    end

    context "with includes of modules in a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        module N
        end
        class A
          include M, N
          include M
        end
      RUBY

      it { expect(definitions[:A][:includes]).to eq(%i[Object N M]) }
    end

    context "with an extend in a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        class A
          extend M
        end
      RUBY

      it { expect(definitions[:"#<Class:A>"][:includes]).to eq(%i[#<Class:Object> M]) }
    end

    context "with an include in a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        module N
          include M
        end
      RUBY

      it { expect(definitions[:N][:includes]).to eq([:M]) }
    end

    context "with undef_method of two names in the singleton class of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          class << self
            undef_method :new, :allocate
          end
        end
      RUBY

      it { expect(method_kinds(:"#<Class:A>")).to eq(new: [:undef_method], allocate: [:undef_method]) }
    end

    context "with undef_method of a method defined before it" do
      let(:source) { <<~RUBY }
        #{prelude}
        def m
        end
        undef_method :m
      RUBY

      it { expect(method_kinds(:Object)).to eq(m: [:undef_method]) }
    end

    context "with attribute declarations of one and two names in a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          attr_accessor :x
          attr_reader :y, :w
          attr_writer :z
        end
      RUBY

      let(:readers) { { x: [:attr_reader], y: [:attr_reader], w: [:attr_reader] } }
      let(:writers) { { "x=": [:attr_writer], "z=": [:attr_writer] } }

      it { expect(method_kinds(:A)).to eq(readers.merge(writers)) }
    end

    context "with attribute declarations in a module and in the singleton class of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          attr_reader :v
        end
        class B
          class << self
            attr_writer :u
          end
        end
      RUBY

      it { expect(method_kinds(:M)).to eq(v: [:attr_reader]) }
      it { expect(method_kinds(:"#<Class:B>")).to eq("u=": [:attr_writer]) }
    end

    context "with an attribute declaration after a method of the same name" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          def x = 1
          attr_reader :x
        end
      RUBY

      it { expect(method_kinds(:A)).to eq(x: [:attr_reader]) }
    end

    context "with definitions in the values of statements that always run once" do
      let(:source) { <<~RUBY }
        #{prelude}
        a = class A
          def m = 1
        end
        b = c = module B
          self
        end
        d = (class D; end; 1)
        e = [class E; end]
        f(class F; end, key: class G; end)
        (class H; end).g
        i = if class I; end then 1 else 2 end
        class J; end && 1
        class K; end || 1
        l = "\#{class L; end}"
        for q in [class M; end]
        end
        n = class N
          o = class O; end
        end
      RUBY

      let(:names) { %i[A B D E F G H I J K L M N] }

      it { expect(definitions[:Object][:constants].keys.drop(2)).to eq(names) }
      it { expect(definitions[:N][:constants]).to eq(O: :"N::O") }
      it { expect(method_names(:A)).to eq(m: [:m]) }
      it { expect(definitions[:B][:kind]).to eq(:module) }
    end

    context "with definitions in values that may not run or may run more than once" do
      let(:source) { <<~RUBY }
        #{prelude}
        a = if x then class A; end else class B; end end
        x && class C; end
        x || class D; end
        a ||= class E; end
        a &&= class F; end
        a&.f(class G; end)
        a.f { class H; end }
        a = -> { class I; end }
        while class J; end
          class K; end
        end
        for q in [1]
          class P; end
        end
        a = case x
            when 1 then class L; end
            end
        a = begin
          class M; end
        rescue
          class N; end
        end
        def m = class O; end
      RUBY

      it { expect(definitions[:Object][:constants]).to eq(object_constants) }
    end

    context "with singleton classes in the values of assignments" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          x = class << self
            def m = 1
          end
        end
        y = class << A
          def n = 1
        end
      RUBY

      it { expect(method_names(:"#<Class:A>")).to eq(m: [:m], n: [:n]) }
      it { expect(definitions).to include(:"#<Class:#<Class:A>>") }
    end

    context "with a class in a value between two definitions of the same method" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          def m = 1
        end
        x = class A
          attr_reader :m
        end
        class A
          def n = 1
        end
      RUBY

      it { expect(method_kinds(:A)).to eq(m: [:attr_reader], n: [:def]) }
    end

    context "with an attribute declaration at the top level" do
      let(:source) { <<~RUBY }
        #{prelude}
        attr_reader :x
      RUBY

      it { expect(method_kinds(:Object)).to be_empty }
    end

    context "with a class whose superclass is written only when it is reopened" do
      let(:source) { <<~RUBY }
        #{prelude}
        class B
        end
        class A
        end
        class A < B
        end
      RUBY

      it { expect(definitions[:A][:includes]).to eq([:B]) }
    end

    context "with a class reopened with a superclass whose name a class in its body also defines" do
      let(:source) { <<~RUBY }
        #{prelude}
        class P3
        end
        class A < P3
          class P3
          end
        end
        class A < P3
        end
      RUBY

      it { expect(definitions[:A][:includes]).to eq([:P3]) }
    end

    context "with definition statements whose constants a module included in the class around them defines" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          class Q
          end
          module K
          end
          module N2
          end
        end
        class Foo
          include M
          class Bar < Q
          end
          include N2
          def Q.w = 1
        end
        class Foo::K::Z
        end
      RUBY

      it { expect(definitions[:"Foo::Bar"][:includes].first).to eq(:"M::Q") }
      it { expect(definitions[:Foo][:includes]).to eq(%i[Object M M::N2]) }
      it { expect(definitions).to include(:"M::K::Z") }
      it { expect(method_names(:"#<Class:M::Q>")).to eq(w: [:w]) }
    end

    context "with the bodies of the singleton classes of a module and of a class with a superclass" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        module M
        end
        class Parent
        end
        class Child < Parent
        end
        class << M
        end
        class << Child
        end
        class << Child
        end
      RUBY

      it { expect(definitions[:"#<Class:#<Class:M>>"]).to eq(singleton_entry.merge(includes: [:"#<Class:Module>"])) }
      it { expect(definitions[:"#<Class:#<Class:Child>>"][:includes]).to eq([:"#<Class:#<Class:Parent>>"]) }
      it { expect(definitions[:"#<Class:#<Class:Parent>>"][:includes]).to eq([:"#<Class:#<Class:Object>>"]) }
      it { expect(definitions[:"#<Class:#<Class:Object>>"][:includes]).to eq([:"#<Class:#<Class:BasicObject>>"]) }
      it { expect(definitions[:"#<Class:#<Class:BasicObject>>"][:includes]).to eq([:"#<Class:Class>"]) }
    end

    context "with a superclass that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class A < Nope
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with an include of a module that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          include Nope
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot resolve constant Nope") }
    end

    context "with an extend of a module that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          extend Nope
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot resolve constant Nope") }
    end

    context "with a method of a class that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}def Nope.get = 1
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with a singleton class of a class that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class << Nope
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with a class inside a class that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class Nope::A
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with a superclass inside a class that nothing defines" do
      let(:source) { <<~RUBY }
        #{prelude}class A < Nope::Base
        end
      RUBY

      it { expect { definitions }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end
  end
end
