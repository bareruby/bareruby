# frozen_string_literal: true

module BareRuby
  class Prompt
    def terminal?
      $stdin.tty? && $stdout.tty?
    end

    def choose(question, choices)
      check_terminal(question)
      values = choices.each.with_index(1).to_h { |(_, value), number| [number.to_s, value] }
      loop do
        $stdout.puts question
        choices.each.with_index(1) { |(text, _), number| $stdout.puts "  #{number}. #{text}" }
        $stdout.print "Enter a number: "
        answer = read_answer(question)
        return values[answer] if values.key?(answer)
      end
    end

    def ask(question, default: nil)
      check_terminal(question)
      loop do
        $stdout.print default ? "#{question} [#{default}]: " : "#{question}: "
        answer = read_answer(question)
        return answer unless answer.empty?
        return default if default
      end
    end

    private

    def check_terminal(question)
      return if terminal?

      raise Error, "cannot ask #{question.inspect} because the input or the output is not a terminal"
    end

    def read_answer(question)
      line = $stdin.gets
      unless line
        # The cursor is still on the line of the question, where the error message would continue.
        $stdout.puts
        raise Error, "the input ended before the answer to #{question.inspect}"
      end
      # In the C locale, Ruby reads the line as US-ASCII, which has no characters for the other bytes of a path.
      encoding = line.encoding == Encoding::US_ASCII ? Encoding::UTF_8 : line.encoding
      # String#strip alone raises an error for a line that contains bytes outside its encoding.
      line.b.strip.force_encoding(encoding)
    end
  end
end
