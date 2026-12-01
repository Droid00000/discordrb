# frozen_string_literal: true

module Discordrb
  # An embed for a message.
  class Embed
    # Mapping of embed flags.
    FLAGS = {
      explicit_content: 1 << 4,
      content_inventory_entry: 1 << 5,
      gore_content: 1 << 6,
      self_harm_content: 1 << 7
    }.freeze

    # @return [String, nil] the URL associated with the embed.
    attr_reader :url

    # @return [Symbol] the type of the embed.
    attr_reader :type

    # @return [Integer] the flags for the embed combined as a bitfield.
    attr_reader :flags

    # @return [String, nil] the title of the embed.
    attr_reader :title

    # @return [Image, nil] the image associated with the embed.
    attr_reader :image

    # @return [Video, nil] the video associated with the embed.
    attr_reader :video

    # @return [Audio, nil] the audio associated with the embed.
    attr_reader :audio

    # @return [Footer, nil] the footer of the embed.
    attr_reader :footer

    # @return [Author, nil] the author of the embed.
    attr_reader :author

    # @return [Array<Field>] the fields of the embed.
    attr_reader :fields

    # @return [Provider, nil] the provider of the embed.
    attr_reader :provider

    # @return [Image, nil] the thumbnail image of the embed.
    attr_reader :thumbnail

    # @return [Time, nil] the timestamp associated with the embed.
    attr_reader :timestamp

    # @return [Array<Component>] the components that will be used to
    #   render the embed.
    attr_reader :components

    # @return [String, nil] the description of the embed.
    attr_reader :description

    # @return [Color, nil] the color of the embed's sidebar, or `nil`.
    attr_reader :accent_color
    alias :accent_colour :accent_color

    # @!visibility private
    def initialize(data, bot)
      @bot = bot
      @url = data[:url]
      @title = data[:title]
      @flags = data[:flags] || 0
      @type = data[:type].to_sym
      @description = data[:description]
      @video = data[:video]&.[](:url) ? Video.new(data[:video], @bot) : nil
      @author = data[:author] ? Author.new(data[:author], @bot) : nil
      @image = data[:image]&.[](:url) ? Image.new(data[:image], @bot) : nil
      @accent_color = data[:color] ? Color.new(data[:color]) : nil
      @footer = data[:footer] ? Footer.new(data[:footer], @bot) : nil
      @timestamp = data[:timestamp] ? Time.iso8601(data[:timestamp]) : nil
      @provider = data[:provider] ? Provider.new(data[:provider], @bot) : nil
      @audio = data[:audio]&.[](:url) ? Audio.new(data[:audio], @bot) : nil
      @thumbnail = data[:thumbnail]&.[](:url) ? Image.new(data[:thumbnail], @bot) : nil
      @fields = data[:fields]&.map { |value| Field.new(value, @bot) } || []
      @components = data[:components]&.filter_map { |item| Components.from_data(item, @bot) } || []
    end

    # @!method content_inventory_entry?
    #   @return [true, false] whether or not the embed is a fallback for a reply to an activity card.
    # @!method gore_content?
    #   @return [true, false] whether or not the embed's media has been flagged as gore by Discord's content scanning.
    # @!method explicit_content?
    #   @return [true, false] whether or not the embed's media has been flagged as NSFW by Discord's content scanning.
    # @!method self_harm_content?
    #   @return [true, false] whether or not the embed's media has been flagged as self-harm by Discord's content scanning.
    FLAGS.each do |name, value|
      define_method("#{name}?") { @flags.anybits?(value) }
    end

    # @!visibility private
    def to_h
      {
        title: @title,
        description: @description,
        url: @url,
        audio: @audio&.to_h,
        color: @accent_color&.to_i,
        image: @image&.to_h,
        thumbnail: @thumbnail&.to_h,
        fields: @fields.any? ? @fields.map(&:to_h) : nil,
        footer: @footer&.to_h,
        author: @author&.to_h,
        timestamp: @timestamp&.iso8601,
        components: @components.any? ? @components.map(&:to_h) : nil
      }.compact
    end

    # A provider for an embed.
    class Provider
      # @return [String, nil] the URL to the provider.
      attr_reader :url

      # @return [String, nil] the name of the provider.
      attr_reader :name

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @name = data[:name]
      end

      # @!visibility private
      def to_h
        { url: @url, name: @name }.compact
      end

      def ==(other)
        return false unless other.is_a?(Provider)

        (@url == other.url) && (@name == other.name)
      end
    end

    # An image file for an embed.
    class Image
      # @return [String] the URI of the image.
      attr_reader :url

      # @return [Integer] the flags for the image.
      attr_reader :flags

      # @return [Integer, nil] the height of the image.
      attr_reader :width

      # @return [Integer, nil] the height of the image.
      attr_reader :height

      # @return [String, nil] a proxied URL of the image.
      attr_reader :proxy_url

      # @return [String, nil] alternate text of the image.
      attr_reader :description

      # @return [Integer, nil] the thumbhash of the image.
      attr_reader :placeholder

      # @return [String, nil] the media type of the image.
      attr_reader :content_type

      # @return [Integer, nil] the version of the thumbhash.
      attr_reader :placeholder_version

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @flags = data[:flags] || 0
        @width = data[:width]
        @height = data[:height]
        @proxy_url = data[:proxy_url]
        @description = data[:description]
        @placeholder = data[:placeholder]
        @content_type = data[:content_type]
        @placeholder_version = data[:placeholder_version]
      end

      # @!visibility private
      def to_h
        { url: @url, description: @description }.compact
      end
    end

    # A video file for an embed.
    class Video
      # @return [String] the URL of the video.
      attr_reader :url

      # @return [Integer] the flags for the video.
      attr_reader :flags

      # @return [Integer, nil] the height of the video.
      attr_reader :width

      # @return [Integer, nil] the height of the video.
      attr_reader :height

      # @return [String, nil] a proxied URL of the video.
      attr_reader :proxy_url

      # @return [String, nil] alternate text of the video.
      attr_reader :description

      # @return [Integer, nil] the thumbhash of the video.
      attr_reader :placeholder

      # @return [String, nil] the media type of the video.
      attr_reader :content_type

      # @return [Integer, nil] the version of the thumbhash.
      attr_reader :placeholder_version

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @flags = data[:flags] || 0
        @width = data[:width]
        @height = data[:height]
        @proxy_url = data[:proxy_url]
        @description = data[:description]
        @placeholder = data[:placeholder]
        @content_type = data[:content_type]
        @placeholder_version = data[:placeholder_version]
      end

      # @!visibility private
      def to_h
        { url: @url, description: @description }.compact
      end
    end

    # An audio file for an embed.
    class Audio
      # @return [String] the URL of the audio.
      attr_reader :url

      # @return [String, nil] a proxied URL of the audio.
      attr_reader :proxy_url

      # @return [String, nil] alternate text of the audio.
      attr_reader :description

      # @return [String, nil] the media type of the audio.
      attr_reader :content_type

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @proxy_url = data[:proxy_url]
        @description = data[:description]
        @content_type = data[:content_type]
      end

      # @!visibility private
      def to_h
        { url: @url, description: @description }.compact
      end
    end

    # A footer for an embed.
    class Footer
      # @return [String] the text of the footer.
      attr_reader :text

      # @return [String, nil] the URI to the footer's icon.
      attr_reader :icon_url

      # @return [String, nil] a proxied URL to the footer's icon.
      attr_reader :proxy_icon_url

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @text = data[:text]
        @icon_url = data[:icon_url]
        @proxy_icon_url = data[:proxy_icon_url]
      end

      # @!visibility private
      def to_h
        { text: @text, icon_url: @icon_url }.compact
      end
    end

    # An author for an embed.
    class Author
      # @return [String, nil] the URL of the author.
      attr_reader :url

      # @return [String, nil] the name of the author.
      attr_reader :name
      alias :text :name

      # @return [String, nil] the URI to the author's icon.
      attr_reader :icon_url

      # @return [String, nil] a proxied URL to the author's icon.
      attr_reader :proxy_icon_url

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @name = data[:name]
        @icon_url = data[:icon_url]
        @proxy_icon_url = data[:proxy_icon_url]
      end

      # @!visibility private
      def to_h
        { url: @url, name: @name, icon_url: @icon_url }.compact
      end
    end

    # A field for an embed.
    class Field
      # @return [String] the title of the field.
      attr_reader :name

      # @return [String] the content of the field.
      attr_reader :value

      # @return [true, false] whether the field should be inline.
      attr_reader :inline
      alias :inline? :inline

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @name = data[:name]
        @value = data[:value]
        @inline = data[:inline]
      end

      # @!visibility private
      def to_h
        { name: @name, value: @value, inline: @inline }.compact
      end
    end
  end
end
