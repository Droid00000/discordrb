# frozen_string_literal: true

module Discordrb
  # Custom errors raised in various places.
  class Errors < RuntimeError
    # Raised for unauthorized HTTP requests.
    class Unauthorized < Errors
      # Default message used for the exception.
      def message
        'The Authorization header was invalid. Ensure your token is correct.'
      end
    end

    # Raised for unauthorized HTTP requests where the associated resource cannot be found.
    class NotFound < Errors
      # @return [Hash] the raw errors.
      attr_reader :raw

      # @return [Integer, nil] The error code that was encoutered.
      attr_reader :code

      # @return [String, Hash, nil] The error message(s) that was encountered.
      attr_reader :raw_message

      # @!visibility private
      def initialize(data = nil)
        @raw = data || {}
        @code = data ? data[:code] : nil
        @raw_message = data ? data[:message] : nil
      end

      # @!visibility private
      def message
        @code ? "#{@code}: #{@raw_message}" : super
      end
    end

    # Raised for HTTP requests that use an invalid HTTP method. Should never raise under normal circumstances.
    class MethodNotAllowed < Errors; end

    # Raised when using a webhook method without an associated token.
    class UnauthorizedWebhook < Errors; end

    # Raised for operations that require an active gateway connection.
    class GatewayRequired < Errors; end

    # Raised for operations that require a gateway intent that was not enabled.
    class MissingIntent < Errors; end

    # Raised when the bot can't do something because its permissions on the guild are insufficient.
    class NoPermission < Errors
      # @return [Hash] the raw errors.
      attr_reader :raw

      # @return [Integer, nil] The error code that was encoutered.
      attr_reader :code

      # @return [String, Hash, nil] The error message(s) that was encountered.
      attr_reader :raw_message

      # @!visibility private
      def initialize(data = nil)
        @raw = data || {}
        @code = data ? data[:code] : nil
        @raw_message = data ? data[:message] : nil
      end

      # @!visibility private
      def message
        @code ? "#{@code}: #{@raw_message}" : super
      end
    end

    # Generic class for errors denoted by API error codes.
    class BadRequest < Errors
      # @return [Hash] the raw errors.
      attr_reader :raw

      # @return [Integer] the error code.
      attr_reader :code

      # @return [Array<Object>] the more precise errors.
      attr_reader :raw_errors

      # @return [String, nil] the error's exact message.
      attr_reader :raw_message

      # @!visibility private
      def initialize(data)
        @raw = data
        @code = data[:code] || 0
        @raw_message = data[:message]
        @raw_errors = data[:errors] || []
      end

      # @!visibility private
      def message
        items = if @raw_errors.one? && !@raw_errors[0][:_errors]
                  nil
                elsif @raw_errors.any?
                  flatten_errors(@raw_errors)
                else
                  []
                end

        if items.nil? && @raw_errors.one? && !@raw_errors[0][:_errors]
          "#{@raw_message} - #{@raw_errors[0][:message]}"
        elsif @raw_errors.empty?
          "#{@raw_code}: #{@raw_message}"
        elsif @code.nil? || @code == 50_035
          "#{@raw_message}\n#{items.map { |error| "\t- #{error}" }.join("\n")}"
        else
          "#{@code}: #{@raw_message}\n#{items.map { |error| "\t- #{error}" }.join("\n")}"
        end
      end

      private

      # @!visibility private
      # @example Flattening errors.
      #   flatten_errors(data['errors'])
      #   # => ["embed.fields[0].name: This field is required", "embed.fields[0].value: This field is required"]
      def flatten_errors(errors, previous_key = nil)
        list = errors.map do |key, sub_error|
          key = key.to_s

          if previous_key
            key = if /\A\d+\Z/.match?(key)
                    "#{previous_key}[#{key}]"
                  else
                    "#{previous_key}.#{key}"
                  end
          end

          if (items = sub_error[:_errors])
            "#{key}: #{items.map { |item| item[:message] }.join(' ')}"
          elsif sub_error.is_a?(String)
            sub_error
          else
            flatten_errors(sub_error, key)
          end
        end

        list.tap(&:flatten!)
      end
    end
  end
end
