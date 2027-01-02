# frozen_string_literal: true

module CompileContext
  # The specs of a pass write every definition in the program, so these inputs leave out the files of core.
  def compile_context(entry_point, core_implementations: [], libraries: {})
    { entry_point:, core_implementations:, libraries:, int_width: 32 }.freeze
  end
end
