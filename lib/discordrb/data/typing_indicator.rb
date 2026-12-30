# frozen_string_literal: true

module Discordrb
  # A user's customized typing indicator.
  class TypingIndicatorStyle
    # Mapping of text types.
    PHRASES = {
      default: 0,
      yapping: 1,
      venting: 2,
      oversharing: 3,
      barking: 4,
      babbling: 5,
      daydreaming: 6,
      meowing: 7,
      purring: 8,
      chirping: 9,
      key_smashing: 10,
      thinking: 11,
      squeaking: 12
    }.freeze

    # Mapping of effect types.
    EFFECTS = {
      default: 0,
      pulse: 1,
      ring: 2,
      wave: 3
    }.freeze

    # @return [Integer] the text of the typing indicator.
    attr_reader :phrase
    alias :text :phrase

    # @return [Integer] the animation of the typing indicator.
    attr_reader :effect

    # @return [Array<Emoji>] the emojis of the typing indicator.
    attr_reader :emojis

    # @!visibility private
    def initialize(data, bot)
      @bot = bot
      @effect = data[:animation]
      @phrase = data[:typing_suggestion]
      @emojis = process_emojis(data[:emojis])
    end

    # @!group Effects

    # @!method default?
    #   @return [true, false] whether or not the indicator dots will use the default animation.
    # @!method pulse?
    #   @return [true, false] whether or not the indicator dots will use the pulsing animation.
    # @!method ring?
    #   @return [true, false] whether or not the indicator dots will use the ringing animation.
    # @!method wave?
    #   @return [true, false] whether or not the indicator dots will use the waving animation.
    EFFECTS.each do |name, value|
      define_method("#{name}?") { @effect == value }
    end

    # @!endgroup

    # @!group Phrases

    # @!method default?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is typing`.
    # @!method yapping?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is yapping`.
    # @!method venting?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is venting`.
    # @!method oversharing?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is oversharing`.
    # @!method barking?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is barking`.
    # @!method babbling?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is babbling`.
    # @!method daydreaming?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is daydreaming`.
    # @!method meowing?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is meowing`.
    # @!method purring?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is purring`.
    # @!method chirping?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is chirping`.
    # @!method key_smashing?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is keysmashing`.
    # @!method thinking?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is thinking`.
    # @!method squeaking?
    #   @return [true, false] whether or not the indicator text will say: `#{display_name} is squeaking`.
    PHRASES.each do |name, value|
      define_method("#{name}?") { @phrase == value }
    end

    # @!endgroup

    # Check if two typing indicators are equal to each other.
    # @param other [Object] The typing indicator to compare against.
    # @return [true, false] Whether or not the typing indicators are the same.
    def ==(other)
      return false unless other.is_a?(TypingStyle)

      @effect == other.effect &&
        @phrase == other.phrase && @emojis == other.emojis
    end

    alias :eql? :==

    # @!visibility private
    def inspect
      "<TypingIndicatorStyle effect=#{@effect} phrase=#{@phrase}>"
    end

    private

    # @!visibility private
    def process_emojis(emojis)
      (emojis || []).map do |emoji|
        if (id = emoji[:custom_emoji_id])
          Emoji.new(emoji.tap { |value| value[:id] = id }, @bot)
        elsif (name = emoji[:unicode_emoji])
          Emoji.new(emoji.tap { |value| value[:name] = name }, @bot)
        end
      end
    end
  end
end
