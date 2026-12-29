# frozen_string_literal: true

require_relative "cpp_lines"
require_relative "cpp_types"
require_relative "node_queries"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Decides the structs, the storages, the strings and the symbols of the whole program in C++, and writes their
          # declarations.
          class ProgramLayout # rubocop:disable Metrics/ClassLength -- one class keeps the tables that the functions share
            include CppTypes
            include NodeQueries

            NAMED_DEFINITIONS = [AST::ClassNode, AST::ModuleNode].freeze
            CLASS_DEFINITIONS = [*NAMED_DEFINITIONS, AST::SingletonClassNode].freeze
            CALLS = [AST::CallNode, AST::SuperNode, AST::NewInstanceNode, AST::YieldNode, AST::ProcCallNode].freeze
            INSTANCE_VARIABLES = [AST::InstanceVariableReadNode, AST::InstanceVariableTargetNode].freeze
            STORAGE_TARGETS = [
              AST::GlobalVariableTargetNode, AST::ConstantTargetNode, AST::ClassVariableTargetNode,
              AST::InstanceVariableTargetNode
            ].freeze
            STATEFUL_TARGETS = [AST::ConstantTargetNode, AST::ClassVariableTargetNode].freeze
            # g++ compiles C++ with the GNU extensions by default, which also reserve typeof.
            KEYWORDS = %w[
              alignas alignof and and_eq asm auto bitand bitor bool break case catch char char8_t char16_t char32_t
              class co_await co_return co_yield compl concept const const_cast consteval constexpr constinit continue
              decltype default delete do double dynamic_cast else enum explicit export extern false float for friend
              goto if inline int long mutable namespace new noexcept not not_eq nullptr operator or or_eq private
              protected public register reinterpret_cast requires return short signed sizeof static static_assert
              static_cast struct switch template this thread_local throw true try typedef typeid typename typeof union
              unsigned using virtual void volatile wchar_t while xor xor_eq
            ].freeze
            Storage = Data.define(:name, :type, :initialized)

            def initialize(root, (nodes, failure_nodes, nodes_by_class), name_counter, native_headers, object_moves)
              @nodes = nodes
              @failure_nodes = failure_nodes
              @nodes_by_class = nodes_by_class
              @name_counter = name_counter
              @native_headers = native_headers
              @object_moves = object_moves
              @members = {}.compare_by_identity
              @storages = {}
              @strings = {}
              collect_tables(root)
            end

            def arrays? = capacities.any?

            # The functions written by hand read the names, and the generated code uses the IDs alone.
            def symbols? = symbol_names.any? || @native_headers.symbols?

            def strings?
              nodes = [AST::StringNode, AST::InterpolatedStringNode]
              @nodes.any? { any_kind?(it, nodes) } || @native_headers.strings?
            end

            # The functions written by hand read and write the data members of these structs.
            def objects_header
              members = instance_variables
              types = definition_order(@native_headers.exposed_types, members)
              definitions = types.flat_map { struct_definition(it, members) }
              includes = [*("array.hpp" if arrays?), *("string.hpp" if strings?),
                          *("moving.hpp" if types.any? { @object_moves.movable?(it) })]
              lines = ["namespace BareRuby::aot {", *pointed_declarations(types, members), *definitions, "}"]
              header_text([*includes.map { "#include \"#{it}\"" }, "", *lines])
            end

            # A data member may point to a struct that is defined after it.
            def struct_lines
              members = instance_variables
              types = @structs.keys.reject { @native_headers.exposed?(it) }
              names = @structs.values_at(*types - [:Object])
              [*names.map { "struct #{it};" }, *types.flat_map { struct_definition(it, members) }]
            end

            def storage_lines
              @storages.each_value.select(&:name).flat_map do |storage|
                next "bool #{storage.name}{true};" if storage.initialized == "true"

                type = storage.type
                value = declaration(storage.name, type) unless valueless?(type)
                [value, ("bool #{storage.initialized}{};" if storage.initialized)].compact
              end
            end

            # The ID of a symbol is the index of its name. ID 0 stands for nil and has no name.
            def symbol_table_lines
              return [] unless symbols?

              entries = ["", *symbol_names].map { "{#{string_literal(it)}, #{it.bytesize}}," }
              ["const ::BareRuby::SymbolName BareRuby::symbol_names[] = {", *CppLines.nested(entries), "};", ""]
            end

            # These objects have no writer, so a chip can keep them in its read-only memory.
            def string_lines
              return [] if @strings.empty?

              definitions = @strings.map do |(_path, _offset, bytes), name|
                "const ::BareRuby::String #{name}{#{string_literal(bytes)}, #{bytes.bytesize}};"
              end
              ["namespace BareRuby::aot {", *definitions, "}", ""]
            end

            # Each evaluation of one literal gives the same object, also where a method is written once for each type of
            # its arguments, and another literal with the same content gives another object.
            def string_address(node)
              span = node.span
              name = @strings[[span.path, span.start_offset, node.value]] ||= @name_counter.numbered("string")
              "&::BareRuby::aot::#{name}"
            end

            def add_storages
              @nodes.select { any_kind?(it, NAMED_DEFINITIONS) }.each { add_class(it) }
              targets = @nodes.select { any_kind?(it, STORAGE_TARGETS) && defines_storage?(it) }
              targets.each { name_storage(it, storage_key(it)) }
            end

            # The functions are inside the namespace of the storages, but main, which comes after them, is not.
            def qualify_storages
              @storages.transform_values! do |storage|
                next storage unless storage.name

                name, initialized = [storage.name, storage.initialized].map { it && it != "true" ? "::BareRuby::aot::#{it}" : it }
                storage.with(name:, initialized:)
              end
            end

            # The block gives the storage for a key that has none.
            def storage(key, &) = @storages.fetch(key, &)

            # The type of the data member of an instance variable: the type that its assignments have, since a read has
            # the type of the value at that point.
            def member_type(node)
              @member_types ||= member_nodes.group_by { [enclosing_self(it).type, it.name] }.transform_values do |same|
                (same.grep(AST::InstanceVariableTargetNode).first || same.first).type
              end
              @member_types[[enclosing_self(node).type, node.name]]
            end

            def storage_key(target)
              case target
              in AST::GlobalVariableTargetNode[name:] then name
              in AST::ConstantTargetNode[name:] then [constant_owner(target), name]
              in AST::ClassVariableTargetNode[name:, owners:] then [owners.first, name]
              in AST::InstanceVariableTargetNode[name:] then [enclosing_self(target).type, name]
              end
            end

            # The names of the storages whose objects a move follows.
            def visited_storages = @storages.each_value.select { it.name && visited?(it.type) }.map(&:name)

            def struct?(type) = @structs.key?(type)

            # The name of the struct inside its namespace.
            def struct_identifier(type) = @structs.fetch(type)

            # The structs of the objects that a move follows, each with the data members that refer to other objects.
            def visited_structs
              members = instance_variables
              types = @structs.keys.select { @object_moves.movable?(it) }
              types.map { [@structs.fetch(it), visited_members(it, members)] }
            end

            def environment?(type) = @environments.key?(type)

            def struct_type(type)
              return "::BareRuby::Array<#{element_cpp_type(type)}>" if array?(type)
              return "::BareRuby::String" if string?(type)

              "::BareRuby::aot::#{@structs.fetch(non_nil_type(type))}"
            end

            # An instance is a pointer to its struct, and nil is the null pointer.
            def instance?(type) = array?(type) || string?(type) || @structs.key?(non_nil_type(type))

            # An element without a C++ value still counts in the length, so a bool takes its place.
            def element_cpp_type(type)
              element = element_type(type)
              valueless?(element) ? "bool" : cpp_type(element)
            end

            def region_type(region)
              return struct_type(region.type) unless array?(region.type)

              "::BareRuby::ArrayRegion<#{element_cpp_type(region.type)}, #{capacities.fetch(region)}>"
            end

            def visited?(type)
              !valueless?(type) && (instance?(type) || proc?(type)) && @object_moves.movable?(type)
            end

            def parameter_type(variable)
              capacities.key?(variable) ? "#{region_type(variable)}*" : cpp_type(variable.type)
            end

            def environment_keys(environment) = environment.variables.flat_map { [it, *@assigned_blocks[it]] }

            def region?(key)
              key.is_a?(AST::VariableDefinitionNode) && key.sub_code_block_name != :variables
            end

            def member?(key) = @members.key?(key)

            def member_name(key) = @members.fetch(key)

            # The parameter of a block variable that its method assigns.
            def assigned_block(variable) = @assigned_blocks[variable]

            def unassigned_block?(variable) = @block_parameters.key?(variable) && !@assigned_blocks.key?(variable)

            # The self of the default value of a parameter is the self of the method, whose scope is not around it.
            def enclosing_self(node)
              parent = node.parent
              scope = parent.is_a?(AST::MethodDefinitionNode) ? parent.body.after : parent
              variable = scope.self_variable if scope.is_a?(AST::ScopeNode)
              variable || enclosing_self(parent)
            end

            # C++ rejects a data member named after a keyword. A name that is a keyword followed by underscores
            # takes one more underscore too, so that no two names meet.
            def field_name(name)
              name = name.to_s.delete_prefix("@")
              KEYWORDS.include?(name.sub(/_*\z/, "")) ? "#{name}_" : name
            end

            def variable_name(variable)
              return variable.name if variable.name
              return "region" unless variable.sub_code_block_name == :variables

              proc?(variable.type) ? "block" : "forwarded"
            end

            # A variable that was never assigned is nil, which is 2 for a Bool that may be nil.
            def declaration(name, type) = "#{cpp_type(type)} #{name}{#{"2" if type == :Bool?}};"

            private

            def collect_tables(root)
              @environments = program_environments(root)
              @block_parameters = method_block_parameters
              @assigned_blocks = assigned_blocks
              @structs = struct_names
            end

            # The region of an array has room for the elements of its literal, which a method may write into a region
            # that its callers pass.
            def capacities = @capacities ||= pass_capacities(literal_capacities, region_arguments)

            def literal_capacities
              arrays = @nodes_by_class[AST::ArrayNode].select(&:region)
              sizes = arrays.to_h { |array| [array.region, chain(array.elements).size] }
              sizes.compare_by_identity
            end

            def region_arguments
              passing = [*CALLS, AST::RaiseExceptionNode, AST::EmbeddedStatementsNode, AST::FailureNode]
              nodes = [*@nodes, *@failure_nodes]
              nodes.select { any_kind?(it, passing) }.flat_map { it.region_arguments.to_a }
            end

            def pass_capacities(capacities, arguments)
              passed, waiting = arguments.partition { capacities.key?(it.parameter) }
              return capacities if passed.empty?

              passed.each { capacities[it.region] = capacities[it.parameter] }
              pass_capacities(capacities, waiting)
            end

            def program_environments(root)
              terminals = @nodes.flat_map { it.sub_code_blocks.values }
              [root.programs, *terminals].flat_map { it.grep(AST::EnvironmentNode) }.to_h { [environment_type(it), it] }
            end

            def method_block_parameters
              methods = @nodes_by_class[AST::MethodDefinitionNode]
              methods.flat_map { it.block_parameter.to_a }.to_h { [it.variable, it] }.compare_by_identity
            end

            # The parameters of the block variables that a method assigns.
            def assigned_blocks
              targets = @nodes_by_class[AST::LocalVariableTargetNode]
              variables = targets.map(&:variable).select { @block_parameters.key?(it) }
              variables.to_h { [it, @block_parameters[it]] }.compare_by_identity
            end

            # Each class whose instances the program creates has its own struct, and so does each pair of types of the
            # ends of a range, since the value of a variable is never an instance of one class at one time and of
            # another class at another time.
            def struct_names
              names = [:Object, *@native_headers.exposed_types].to_h { [it, it.to_s] }
              [*@nodes, *@failure_nodes].each do |node|
                type = created_type(node)
                names[type] ||= @name_counter.numbered(struct_name(type)) if type
              end
              @environments.each_key { names[it] = @name_counter.numbered("Environment") }
              names
            end

            # A C++ function may raise an exception that no Ruby code creates.
            def created_type(node)
              case node
              in AST::NewInstanceNode | AST::RangeNode
                instance_type(node) if node.region
              in AST::RaiseExceptionNode | AST::RescueNode then node.exception_class
              else nil
              end
            end

            def struct_name(type) = range?(type) ? "Range" : type[/[^:]+\z/]

            def struct_definition(type, members)
              nested = @native_headers.exposed_types.select { enclosing_types(it).last == type }
              lines = [*nested.map { "struct #{it.to_s.split("::").last};" }, *data_members(type, members)]
              name = @structs.fetch(type)
              bases = base_types(type)
              name += " : #{bases.join(", ")}" if bases.any?
              lines.empty? ? ["struct #{name} {};"] : ["struct #{name} {", *CppLines.nested(lines), "};"]
            end

            # The struct of an ancestor that is movable already gives the data member for moves.
            def base_types(type)
              ancestors = @native_headers.exposed_ancestors(type)
              bases = ancestors.last(1).map { struct_type(it) }
              movable = @object_moves.movable?(type) && ancestors.none? { @object_moves.movable?(it) }
              movable ? [*bases, "::BareRuby::moving::Movable"] : bases
            end

            def pointed_declarations(types, members)
              pointed = types.flat_map { members.fetch(it, []) }.map { pointed_type(it.type) } & @structs.keys
              @structs.values_at(*pointed).grep_v(/::/).map { "struct #{it};" }
            end

            # C++ names a nested struct only after the definition of the struct around it.
            def definition_order(types, members, visited = [])
              types.flat_map do |type|
                next [] if visited.include?(type)

                visited << type
                pointed = members.fetch(type, []).map { pointed_type(it.type) }.select { @native_headers.exposed?(it) }
                outer = [*@native_headers.exposed_ancestors(type), *[type, *pointed].flat_map { enclosing_types(it) }]
                [*definition_order(outer, members, visited), type]
              end
            end

            def visited_members(type, members)
              types = if range?(type) then %w[begin end].zip(end_types(type))
                      elsif @environments.key?(type) then environment_members(@environments.fetch(type))
                      else object_members(type, members)
                      end
              types.select { visited?(it.last) }.map(&:first)
            end

            def object_members(type, members)
              owners = [type, *@native_headers.exposed_ancestors(type)]
              members.values_at(*owners).compact.flatten.map { [field_name(it.name), it.type] }.uniq
            end

            def environment_members(environment)
              keys = environment_keys(environment).select { @members.key?(it) && !region?(it) }
              members = keys.map { [@members.fetch(it), key_type(it)] }
              environment.outer ? [*members, ["outer", environment_type(environment.outer)]] : members
            end

            def data_members(type, members)
              return range_fields(type) if range?(type)
              return environment_fields(@environments.fetch(type)) if @environments.key?(type)

              fields(members.fetch(type, []))
            end

            # The variables of the scopes that one environment serves may have the same name. A key is a variable, or
            # the parameter of a block variable that is assigned, which stands for the block that the call passed.
            def environment_fields(environment)
              fields = named_members(environment).map { member_declaration(it) }
              fields << "#{struct_type(environment_type(environment.outer))}* outer{};" if environment.outer
              fields
            end

            def named_members(environment)
              keys = environment_keys(environment).reject { valueless?(key_type(it)) }
              keys.each { @members[it] = @name_counter.numbered(it == key_variable(it) ? variable_name(it) : "block") }
            end

            # The objects that a block stores in the variables outside of it live in regions outside of it.
            def member_declaration(key)
              return "#{region_type(key)}* #{@members.fetch(key)}{};" if region?(key)

              declaration(@members.fetch(key), key_type(key))
            end

            def key_variable(key) = key.is_a?(AST::ParameterNode) ? key.variable : key

            def key_type(key) = key_variable(key).type

            # An end that is always nil has no C++ value, so it has no data member.
            def range_fields(type)
              members = %w[begin end exclude_end].zip([*end_types(type), :Bool])
              members.filter_map { |name, member| declaration(name, member) unless valueless?(member) }
            end

            # A read has the type of the value at that point, so the assignments give the type of the data member.
            def fields(nodes)
              types = nodes.to_h { [field_name(it.name), it.type] }
              nodes.grep(AST::InstanceVariableTargetNode).each { types[field_name(it.name)] = it.type }
              types.map { |name, type| declaration(name, type) }
            end

            def instance_variables
              nodes = stored_variables
              places = nodes.select { in_method?(it) }.to_h { [[lexical_class(it), it.name], true] }
              nodes.group_by { member_owner(enclosing_self(it).type, it.name, places) }.each_value { check_types(it) }
            end

            # A variable whose type holds no C++ value has no data member.
            def stored_variables = member_nodes.reject { valueless?(it.type) }

            def member_nodes = @nodes.select { any_kind?(it, INSTANCE_VARIABLES) && it.type }

            # The statements of the top level run on one object only, so the subclasses do not have their variables.
            def in_method?(node)
              enclosing_self(node).parent.parent.is_a?(AST::MethodDefinitionNode)
            end

            # A function that takes an instance of an ancestor reads the variables that the methods of the ancestor use.
            def member_owner(type, name, places)
              @native_headers.exposed_ancestors(type).find do |ancestor|
                @native_headers.ancestors(ancestor).any? { places.key?([it, name]) }
              end || type
            end

            # One struct has one type for each data member, whatever subclass the instance is of.
            def check_types(nodes)
              nodes.grep(AST::InstanceVariableTargetNode).group_by(&:name).each do |name, same|
                types = same.map(&:type).uniq
                next if types.one?

                span = same.find { it.type != types.first }.span
                raise Compiler::Error, "#{span.path}:#{span.start_line}: #{name} has the types #{types.join(", ")}"
              end
            end

            # A constant that names a class always has a value, since its class exists from the start of the program.
            # It has no storage until name_storage finds an assignment that may give it nil.
            #
            # The path of a definition has no types, so the full name of the class tells which class has the constant.
            # A class in a branch has no name, because InferTypes does not define it.
            def add_class(node)
              type = node.body_scope.self_variable.type
              return unless type

              owner = AST::TypeName.enclosing(class_name(type)).last || :Object
              @storages[[owner, node.constant_path.after.name]] = Storage.new(nil, type, "true")
            end

            # The type of an assignment to a class variable covers every class it may write to, so the storage of
            # a class takes its type from the assignments whose search starts at that class. An instance variable
            # belongs to its self, so it is a storage of the program only where self is a class or module.
            def defines_storage?(target)
              return false if target.type.nil?

              case target
              in AST::ClassVariableTargetNode then target.owners.first == lexical_class(target, NAMED_DEFINITIONS)
              in AST::InstanceVariableTargetNode then class_value?(enclosing_self(target).type)
              else true
              end
            end

            # A global or instance variable that was never assigned is nil, so it has no variable that tells whether
            # it was.
            def name_storage(target, key)
              type = target.type
              known = @storages[key]
              stateful = known.nil? && any_kind?(target, STATEFUL_TARGETS)
              return if known&.name || (!stateful && valueless?(type))

              name = @name_counter.numbered(target.name.to_s.delete("$@"))
              @storages[key] = Storage.new(name, type, stateful ? "#{name}_initialized" : known&.initialized)
            end

            # An array points to its elements, whose struct needs a declaration too.
            def pointed_type(type) = array?(type) ? pointed_type(element_type(type)) : non_nil_type(type)

            def lexical_class(node, definitions = CLASS_DEFINITIONS)
              definition = node.each_ancestor.find { any_kind?(it, definitions) }
              definition ? class_name(definition.body_scope.self_variable.type) : :Object
            end

            def constant_owner(target)
              return lexical_class(target) unless target.qualified

              target.receiver.after.terminal? ? :Object : class_name(chain_type(target.receiver))
            end

            def symbol_names
              @symbol_names ||= begin
                symbols = @nodes_by_class[AST::SymbolNode]
                symbols.to_h { [it.id, it.value.name] }.sort.map(&:last)
              end
            end
          end
        end
      end
    end
  end
end
