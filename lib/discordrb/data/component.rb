# frozen_string_literal: true

module Discordrb
  # Components are interactable interfaces that can be attached to messages.
  module Components
    # Mapping of component types.
    TYPES = Webhooks::View::COMPONENT_TYPES

    # @!visibility private
    def self.from_data(data, bot)
      case data[:type]
      when Webhooks::View::COMPONENT_TYPES[:action_row]
        ActionRow.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:button]
        Button.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:string_select], Webhooks::View::COMPONENT_TYPES[:user_select], Webhooks::View::COMPONENT_TYPES[:role_select], Webhooks::View::COMPONENT_TYPES[:mentionable_select], Webhooks::View::COMPONENT_TYPES[:channel_select]
        SelectMenu.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:text_input]
        TextInput.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:section]
        Section.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:text_display]
        TextDisplay.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:thumbnail]
        Thumbnail.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:media_gallery]
        MediaGallery.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:file]
        File.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:separator]
        Separator.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:container]
        Container.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:label]
        Label.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:file_upload]
        FileUpload.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:radio_group]
        RadioGroup.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:checkbox_group]
        CheckboxGroup.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:checkbox]
        Checkbox.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:collapsible]
        Collapsible.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:overflow_menu]
        OverflowMenu.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:menu_action_item]
        OverflowMenu::Item.new(data, bot)
      when Webhooks::View::COMPONENT_TYPES[:color_picker]
        ColorPicker.new(data, bot)
      end
    end

    # Represents a row of components.
    class ActionRow
      include Enumerable

      # @return [Integer] the numeric identifier of the action row.
      attr_reader :id

      # @return [Array<Components>] the components contained within the action row.
      attr_reader :components

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @components = data[:components].filter_map { |component| Components.from_data(component, @bot) }
      end

      # Iterate over each component in the row.
      # @return [Array, Enumerator]
      def each(&block)
        @components.each(&block)
      end

      # Get all of the buttons in the action row.
      # @return [Array<Button>] All of the buttons in the action row.
      def buttons
        @components.select { |component| component.is_a?(Button) }
      end

      # Get all of the select menus in the action row.
      # @return [Array<SelectMenu>] All of the select menus in the action row.
      def select_menus
        @components.select { |component| component.is_a?(SelectMenu) }
      end

      # Get all of the overflow menus in the action row.
      # @return [Array<OverflowMenu>] All of the overflow menus in the action row.
      def overflow_menus
        @components.select { |component| component.is_a?(OverflowMenu) }
      end

      # @!visibility private
      def to_a
        @components
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:action_row], components: @components.map(&:to_h) }.compact
      end
    end

    # An interactable button component.
    class Button
      # @return [Integer] the numeric identifier of the button.
      attr_reader :id

      # @return [String] the label of the button.
      attr_reader :label

      # @return [Integer] the style of the button.
      attr_reader :style

      # @return [String] the custom ID of the button.
      attr_reader :custom_id

      # @return [true, false] whether or not the button is disabled.
      attr_reader :disabled
      alias :disabled? :disabled

      # @return [String, nil] the URL of the button if applicable.
      attr_reader :url

      # @return [Emoji, nil] the custom emoji of the button component.
      attr_reader :emoji

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @label = data[:label]
        @style = data[:style]
        @custom_id = data[:custom_id]
        @disabled = data[:disabled]
        @url = data[:url]
        @emoji = Emoji.new(data[:emoji], @bot) if data[:emoji]
      end

      # @!method primary?
      #   @return [true, false] whether the button is a primary option in the group.
      # @!method secondary?
      #   @return [true, false] whether the button denotes a secondary option in the group.
      # @!method success?
      #   @return [true, false] whether the button denotes a success action in the group.
      # @!method danger?
      #   @return [true, false] whether the button denotes a dangerous action in the group.
      # @!method link?
      #   @return [true, false] whether the button is a container for a URL that will open upon click.
      Webhooks::View::BUTTON_STYLES.each do |name, value|
        define_method("#{name}?") { @style == value }
      end

      # Await a button click.
      def await_click(key, **attributes, &block)
        @bot.add_await(key, Discordrb::Events::ButtonEvent, { custom_id: @custom_id }.merge!(attributes), &block)
      end

      # Await a button click, blocking.
      def await_click!(**attributes, &block)
        @bot.add_await!(Discordrb::Events::ButtonEvent, { custom_id: @custom_id }.merge!(attributes), &block)
      end

      # @!visibility private
      attr_writer :modified_data

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:button], label: @label, style: @style, custom_id: @custom_id, disabled: @disabled, url: @url, emoji: @emoji&.to_h, **@modified_data }.compact
      end
    end

    # An interactable select menu component.
    class SelectMenu
      # A select menu option.
      class Option
        # @return [String] the label of the option.
        attr_reader :label

        # @return [String] the value of the option.
        attr_reader :value

        # @return [String, nil] the description of the option.
        attr_reader :description

        # @return [Emoji, nil] the emoji of the option, or `nil`.
        attr_reader :emoji

        # @!visibility private
        def initialize(data)
          @label = data[:label]
          @value = data[:value]
          @description = data[:description]
          @emoji = Emoji.new(data[:emoji], @bot) if data[:emoji]
        end

        # @!visibility private
        def to_h
          { label: @label, value: @value, description: @description, emoji: @emoji&.to_h }.compact
        end
      end

      # @return [Integer] the numeric identifier of the select menu.
      attr_reader :id

      # @return [Integer] the specific sub-type of the select menu.
      attr_reader :type

      # @return [Array<String>] the submitted values from the modal.
      attr_reader :values

      # @return [String] the custom ID used to identify the select menu.
      attr_reader :custom_id

      # @return [Integer, nil] the minimum amount of values that be selected.
      attr_reader :max_values

      # @return [Integer, nil] the maximum amount of values that can be selected.
      attr_reader :min_values

      # @return [String, nil] the default placeholder text shown on the select menu.
      attr_reader :placeholder

      # @return [Array<Option>] the options in the select menu, or the selected options.
      attr_reader :options

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @type = data[:type]
        @values = data[:values] || []
        @custom_id = data[:custom_id]
        @max_values = data[:max_values]
        @min_values = data[:min_values]
        @placeholder = data[:placeholder]
        @options = data[:options]&.map { |option| Option.new(option) } || []
      end

      # @!visibility private
      def to_h
        { id: @id, type: @type, custom_id: @custom_id, max_values: @max_values, min_values: @min_values, placeholder: @placeholder, options: @options.map(&:to_h) }.compact
      end
    end

    # A free-form text input bar in a modal.
    class TextInput
      # @return [Integer] the numeric identifier of the text input.
      attr_reader :id

      # @return [String, nil] the value the user typed into the text input.
      attr_reader :value

      # @return [String] the developer-defined identifier for the text input.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @value = data[:value]
        @custom_id = data[:custom_id]
      end
    end

    # A grouping of components with a contextual accessory.
    class Section
      # @return [Integer] the numeric identifier of the section.
      attr_reader :id

      # @return [Components] the contextual accessory of the section.
      attr_reader :accessory

      # @return [Array<Components>] the child components of the section.
      attr_reader :components

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @accessory = Components.from_data(data[:accessory], @bot)
        @components = data[:components].filter_map { |component| Components.from_data(component, @bot) }
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:section], accessory: @accessory.to_h, components: @components.map(&:to_h) }
      end
    end

    # A content component representing message content.
    class TextDisplay
      # @return [Integer] the numeric identifier of the text display.
      attr_reader :id

      # @return [String] the content to be displayed for the text display.
      attr_reader :content

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @content = data[:content]
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:text_display], content: @content }
      end
    end

    # A content component that compactly displays media.
    class Thumbnail
      # @return [Integer] the numeric identifier of the thumbnail.
      attr_reader :id

      # @return [Integer] the size used to display the thumbnail image.
      attr_reader :size

      # @return [MediaItem] the unfurled media content of the thumbnail.
      attr_reader :media

      # @return [true, false] whether or not the thumbnail's media should
      #   be blurred out.
      attr_reader :spoiler
      alias spoiler? spoiler

      # @return [String, nil] the alternative text for the thumbnail's media.
      attr_reader :description

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @size = data[:size] || 0
        @spoiler = data[:spoiler]
        @description = data[:description]
        @media = MediaItem.new(data[:media], @bot)
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:thumbnail], media: @media.to_h, spoiler: @spoiler, size: @size, description: @description }.compact
      end
    end

    # A grouping of media attachments in an organized gallery format.
    class MediaGallery
      # @return [Integer] the numeric identifier of the media gallery.
      attr_reader :id

      # @return [Array<Item>] the media items contained within the media gallery.
      attr_reader :items

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @items = data[:items].map { |item| Item.new(item, @bot) }
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:media_gallery], items: @items.map(&:to_h) }.compact
      end

      # A singular media attachment.
      class Item
        # @return [MediaItem] the unfurled media content of the gallery item.
        attr_reader :media

        # @return [true, false] whether or not the gallery item's media should
        #   be blurred out.
        attr_reader :spoiler
        alias spoiler? spoiler

        # @return [String, nil] the alternative text for the gallery item's media.
        attr_reader :description

        # @!visibility private
        def initialize(data, bot)
          @bot = bot
          @spoiler = data[:spoiler]
          @description = data[:description]
          @media = MediaItem.new(data[:media], @bot)
        end

        # @!visibility private
        def to_h
          { media: @media.to_h, spoiler: @spoiler, description: @description }.compact
        end
      end
    end

    # A component that adds vertical padding and visual division.
    class Separator
      # @return [Integer] the numeric identifier of the separator.
      attr_reader :id

      # @return [true, false] whether or not a visual divider should be displayed.
      attr_reader :divider
      alias divider? divider

      # @return [Integer] the size of the separator's padding. `1` for little padding,
      #   and `2` for big padding.
      attr_reader :spacing

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @divider = data[:divider]
        @spacing = data[:spacing]
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:separator], divider: @divider, spacing: @spacing }.compact
      end
    end

    # A collection of components in an embed-like format.
    class Container
      # @return [Integer] the numeric identifier of the container.
      attr_reader :id

      # @return [Color, nil] the color of the container's side bar.
      attr_reader :color
      alias colour color

      # @return [true, false] whether or not the container should be
      #   blurred out.
      attr_reader :spoiler
      alias spoiler? spoiler

      # @return [Array<Components>] the child components of the container.
      attr_reader :components

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @spoiler = data[:spoiler]
        @color = Color.new(data[:accent_color]) if data[:accent_color]
        @components = data[:components].filter_map { |component| Components.from_data(component, @bot) }
      end

      # Get the buttons contained within the container.
      # @return [Array<Button>] The buttons within the container.
      def buttons
        @components.flat_map do |component|
          case component
          when ActionRow
            component.buttons
          when Section
            component.accessory if component.accessory.is_a?(Button)
          end
        end.compact
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:container], spoiler: @spoiler, accent_color: @color&.to_i, components: @components.map(&:to_h) }.compact
      end
    end

    # A component that allows you to display an attachment.
    class File
      # @return [Integer] the numeric identifier of the file.
      attr_reader :id

      # @return [String] the name of the file that was uploaded.
      attr_reader :name

      # @return [Integer] the size of the file that was uploaded
      #   in bytes.
      attr_reader :size

      # @return [MediaItem] the unfurled media item of the file.
      attr_reader :media

      # @return [true, false] whether or not the file should be
      #   blurred out.
      attr_reader :spoiler
      alias spoiler? spoiler

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @name = data[:name]
        @size = data[:size]
        @spoiler = data[:spoiler]
        @media = MediaItem.new(data[:file], @bot)
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:file], spoiler: @spoiler, file: @media.to_h }
      end
    end

    # Resolved metadata about a piece of media.
    class MediaItem
      # Mapping of flags.
      FLAGS = {
        animated: 1 << 0
      }.freeze

      # Mapping of content scan flags.
      CONTENT_SCAN_FLAGS = {
        explicit_content: 1 << 0,
        gore_content: 1 << 1,
        self_harm_content: 1 << 2
      }.freeze

      # @return [String] the URL to the media item.
      attr_reader :url

      # @return [Integer] the flags of the media item.
      attr_reader :flags

      # @return [Integer, nil] the width of the media item.
      attr_reader :width

      # @return [Integer, nil] the height of the media item.
      attr_reader :height

      # @return [String, nil] the proxied URL to the media item.
      attr_reader :proxy_url

      # @return [String, nil] the placeholder of the media item.
      attr_reader :placeholder

      # @return [String, nil] the content type of the media item.
      attr_reader :content_type

      # @return [Integer, nil] the ID of the uploaded attachment. Only present
      #   when the media item was uploaded via an `attachment://<filename>` reference.
      attr_reader :attachment_id

      # @return [Integer] the results of Discord's content scanning combined as a bitfield.
      attr_reader :content_scan_flags

      # @return [Integer, nil] the version of the thumbhash for images and videos, if applicable.
      attr_reader :placeholder_version

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @url = data[:url]
        @width = data[:width]
        @flags = data[:flags]
        @height = data[:height]
        @proxy_url = data[:proxy_url]
        @placeholder = data[:placeholder]
        @content_type = data[:content_type]
        @attachment_id = data[:attachment_id]&.to_i
        @placeholder_version = data[:placeholder_version]
        @content_scan_flags = data[:content_scan_metadata]&.[](:flags) || 0
      end

      # @!method animated?
      #   @return [true, false] whether or not the media item is animated.
      FLAGS.each do |name, value|
        define_method("#{name}?") { @flags.anybits?(value) }
      end

      # @!method gore_content?
      #   @return [true, false] whether or not the media item has been flagged as gore by Discord's content scanning.
      # @!method explicit_content?
      #   @return [true, false] whether or not the media item has been flagged as NSFW by Discord's content scanning.
      # @!method self_harm_content?
      #   @return [true, false] whether or not the media item has been flagged as self-harm by Discord's content scanning.
      CONTENT_SCAN_FLAGS.each do |name, value|
        define_method("#{name}?") { @content_scan_flags.anybits?(value) }
      end

      # @!visibility private
      def to_h
        { url: @url, attachment_id: @attachment_id }.compact
      end
    end

    # A parent component for interactive modal components.
    class Label
      # @return [Integer] the numeric identifier of the label.
      attr_reader :id

      # @return [Components] the interactive component of the label.
      attr_reader :component

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @component = Components.from_data(data[:component], @bot)
      end
    end

    # A surface that allows users to upload files in a modal.
    class FileUpload
      # @return [Integer] the numeric identifier of the file upload.
      attr_reader :id

      # @return [Array<Integer>] the IDs of the uploaded attachments.
      attr_reader :values

      # @return [String] the developer-defined identifier for the file upload.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @custom_id = data[:custom_id]
        @values = data[:values].map(&:to_i)
      end
    end

    # A grouping of radio buttons in a modal.
    class RadioGroup
      # @return [Integer] the numeric identifier of the radio group.
      attr_reader :id

      # @return [String, nil] whether or not a radio button was selected.
      attr_reader :value

      # @return [String] the developer-defined identifier of the radio group.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @value = data[:value]
        @custom_id = data[:custom_id]
      end
    end

    # A grouping of checkboxes in a modal.
    class CheckboxGroup
      # @return [Integer] the numeric identifier of the checkbox group.
      attr_reader :id

      # @return [Array<String>] the values of the selected checkbox buttons.
      attr_reader :values

      # @return [String] the developer-defined identifier of the checkbox group.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @values = data[:values]
        @custom_id = data[:custom_id]
      end
    end

    # A checkbox that can be ticked in a modal.
    class Checkbox
      # @return [Integer] the numeric identifier of the checkbox.
      attr_reader :id

      # @return [true, false] whether or not the checkbox was selected.
      attr_reader :value
      alias value? value

      # @return [String] the developer-defined identifier of the checkbox.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @value = data[:value]
        @custom_id = data[:custom_id]
      end
    end

    # A hexadecimal color picker.
    class ColorPicker
      # @return [Integer] the numeric identifier of the color picker.
      attr_reader :id

      # @return [Color, nil] the color that the user selected, or `nil`.
      attr_reader :value

      # @return [String] the developer-defined identifier of the color picker.
      attr_reader :custom_id

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @custom_id = data[:custom_id]
        @value = Color.new(data[:value]) if data[:value]
      end
    end

    # A button with grouped menu items.
    class OverflowMenu
      # @return [Integer] the numeric identifier of the overflow menu.
      attr_reader :id

      # @return [Array<OverflowMenu::Group>] the groups within the overflow menu.
      attr_reader :groups

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @groups = data[:groups].map { |group| Group.new(group, @bot) }
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:overflow_menu], groups: @groups.map(&:to_h) }
      end

      # A grouping of one or more menu items.
      class Group
        # @return [String, nil] the label of the overflow menu group.
        attr_reader :label

        # @return [Array<Item>] the action items within the overflow menu group.
        attr_reader :components

        # @!visibility private
        def initialize(data, bot)
          @bot = bot
          @label = data[:label]
          @components = data[:components].filter_map { |component| Components.from_data(component, @bot) }
        end

        # @!visibility private
        def to_h
          { label: @label, components: @components.map(&:to_h) }.compact
        end
      end

      # A single item within an overflow menu.
      class Item
        # @return [Integer] the numeric identifier of the menu item.
        attr_reader :id

        # @return [String, nil] the URL of the menu item for the `:link` style.
        attr_reader :url

        # @return [String] the label of the menu item; maximum of 80 characters.
        attr_reader :label

        # @return [Integer] the style of the menu item; one of `1`, `2`, or `3`.
        attr_reader :style

        # @return [Emoji, nil] the emoji of the menu item, or `nil` if no emoji.
        attr_reader :emoji

        # @return [true, false] whether or not the menu item is currently un-clickable.
        attr_reader :disabled
        alias :disabled? :disabled

        # @return [String] the 1-100 character custom ID used to identify the menu item.
        attr_reader :custom_id

        # @return [String, nil] the description of the menu item, or `nil` if no description.
        attr_reader :description

        # @!visibility private
        def initialize(data, bot)
          @bot = bot
          @id = data[:id]
          @url = data[:url]
          @label = data[:label]
          @style = data[:style]
          @emoji = Emoji.new(data[:emoji], @bot) if data[:emoji]
          @disabled = data[:disabled]
          @custom_id = data[:custom_id]
          @description = data[:description]
        end

        # @!method link?
        #   @return [true, false] whether or not the style of the menu item is `:link`.
        # @!method danger?
        #   @return [true, false] whether or not the style of the menu item is `:danger`.
        # @!method default?
        #   @return [true, false] whether or not the style of the menu item is `:default`.
        Webhooks::View::MENU_ITEM_STYLES.each do |name, value|
          define_method("#{name}?") { @style == value }
        end

        attr_writer :modified_data

        # @!visibility private
        def to_h
          { id: @id, type: TYPES[:menu_action_item], url: @url, label: @label, style: @style, emoji: @emoji&.to_h, disabled: @disabled, custom_id: @custom_id, description: @description, **@modified_data }.compact
        end
      end
    end

    # A cheveron containing groups of components.
    class Collapsible
      # @return [Integer] the numeric identifier of the collapsible.
      attr_reader :id

      # @return [Array<Collapsible::Group>] the groups within the collapsible.
      attr_reader :groups

      # @!visibility private
      def initialize(data, bot)
        @bot = bot
        @id = data[:id]
        @groups = data[:items].map { |group| Group.new(group, @bot) }
      end

      # @!visibility private
      def to_h
        { id: @id, type: TYPES[:collapsible], items: @groups }
      end

      # A cheveron containing one or more components.
      class Group
        # @return [String] the label of the collapsible group.
        attr_reader :label

        # @return [true, false] whether or not the components within the
        #   collapsible group are expanded/displayed by default.
        attr_reader :expanded
        alias :expanded? :expanded

        # @return [Array<Components>] the components within the collapsible group.
        attr_reader :components

        # @return [String, nil] the optional description of the collapsible group.
        attr_reader :description

        # @!visibility private
        def initialize(data, bot)
          @bot = bot
          @label = data[:label]
          @expanded = data[:expanded]
          @description = data[:description]
          @components = data[:components].filter_map { |component| Components.from_data(component, @bot) }
        end

        # @!visibility private
        def to_h
          { label: @label, components: @components.map(&:to_h) }
        end
      end
    end
  end
end
