# frozen_string_literal: true

module Grape
  module Validations
    module Validators
      # Accepts a path that stays inside the directory it is joined onto:
      #
      #   params do
      #     requires :filename, type: String, file_path: true
      #   end
      #
      # It rejects a path that is absolute, has a +.+ or +..+ segment, or holds
      # a control character, taking a backslash for a separator as well as a
      # slash, as it reads before and after every further percent-decoding.
      class FilePathValidator < Base
        shared_across_scopes
        default_message_key :file_path

        UNSAFE = %r{\A[/\\]|(?:\A|[/\\])\.{1,2}(?:[/\\]|\z)|[[:cntrl:]]}
        private_constant :UNSAFE

        def initialize(...)
          super
          @enabled = option_value
          raise ArgumentError, "file_path takes true or false, not `#{@enabled.inspect}`" unless [true, false].include?(@enabled)
        end

        def validate_param!(attr_name, params)
          return unless @enabled

          value = params[attr_name]
          return if value.is_a?(Array) ? value.all? { |path| allowed?(path) } : allowed?(value)

          validation_error!(attr_name)
        end

        private

        def allowed?(path)
          path.nil? || (path.is_a?(String) && stays_inside?(path))
        end

        # A param is percent-decoded once on its way in, and code that hands it
        # on, in a URL or to another service, can decode it again: +%2e%2e%2f+
        # is then as unsafe as +../+.
        def stays_inside?(path)
          path = scrub(path)
          until UNSAFE.match?(path)
            return true unless path.include?('%')

            decoded = scrub(Rack::Utils.unescape_path(path))
            return true if decoded == path

            path = decoded
          end
          false
        end
      end
    end
  end
end
