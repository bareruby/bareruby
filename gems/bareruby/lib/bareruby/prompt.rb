# frozen_string_literal: true

module BareRuby
  class Prompt
    def terminal?
      $stdin.tty? && $stdout.tty?
    end

    def choose(question, choices)
      values = choices.each.with_index(1).to_h { |(_, value), number| [number.to_s, value] }
      loop do
        $stdout.puts question
        choices.each.with_index(1) { |(text, _), number| $stdout.puts "  #{number}. #{text}" }
        $stdout.print "Enter a number: "
        answer = read_answer
        return values[answer] if values.key?(answer)
      end
    end

    def ask(question, default: nil)
      loop do
        $stdout.print default ? "#{question} [#{default}]: " : "#{question}: "
        answer = read_answer
        return answer unless answer.empty?
        return default if default
      end
    end

    private

    def read_answer
      line = $stdin.gets
      # In the C locale, Ruby reads the line as US-ASCII, which has no characters for the other bytes of a path.
      encoding = line.encoding == Encoding::US_ASCII ? Encoding::UTF_8 : line.encoding
      # String#strip alone raises an error for a line that contains bytes outside its encoding.
      line.b.strip.force_encoding(encoding)
    end
  end
end
