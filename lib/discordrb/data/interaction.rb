# frozen_string_literal: true

require 'discordrb/webhooks'

module Discordrb
  # Base class for interaction objects.
  class Interaction
    include Snowflake

    # Interaction types.
    # @see https://discord.com/developers/docs/interactions/slash-commands#interaction-interactiontype
    TYPES = {
      ping: 1,
      command: 2,
      component: 3,
      autocomplete: 4,
      modal_submit: 5
    }.freeze

    # Interaction response types.
    # @see https://discord.com/developers/docs/interactions/slash-commands#interaction-response-interactioncallbacktype
    CALLBACK_TYPES = {
      pong: 1,
      channel_message: 4,
      deferred_message: 5,
      deferred_update: 6,
      update_message: 7,
      autocomplete: 8,
      modal: 9
    }.freeze

    # Interaction context types.
    # @see https://discord.com/developers/docs/interactions/receiving-and-responding#interaction-object-interaction-context-types
    CONTEXTS = {
      guild: 0,
      bot_dm: 1,
      private_channel: 2
    }.freeze

    # Application integration types.
    # @see https://discord.com/developers/docs/resources/application#application-object-application-integration-types
    INTEGRATION_TYPES = {
      guild: 0,
      user: 1
    }.freeze

    # @return [Integer] the type of the interaction.
    # @see TYPES
    attr_reader :type

    # @return [User, Member] the user that initiated the interaction.
    attr_reader :user

    # @return [Integer, nil] the ID of the guild the interaction originates from.
    attr_reader :guild_id

    # @return [Integer] the ID of the channel the interaction originates from.
    attr_reader :channel_id

    # @return [Channel] the channel where the interaction originates from.
    attr_reader :channel

    # @return [Integer] the ID of the application associated with the interaction.
    attr_reader :application_id

    # @return [String] the interaction token.
    attr_reader :token

    # @return [Integer] the version of the interaction. Currently always `1`.
    attr_reader :version

    # @return [Hash] the inner `data` of the interaction.
    attr_reader :data

    # @return [Interactions::Message, nil] the message associated with the interaction.
    attr_reader :message

    # @return [Array<ActionRow>] the modal components associated with the interaction.
    attr_reader :components

    # @return [Permissions] the permissions that the application has where the interaction originates from.
    attr_reader :application_permissions

    # @return [String] the selected language of the user that initiated the interaction.
    attr_reader :user_locale

    # @return [String, nil] the selected language of the guild that the interaction originates from.
    attr_reader :guild_locale

    # @return [Integer] the context of where the interaction was initiated from.
    attr_reader :context

    # @return [Integer] the maximum number of bytes an attachment can have when responding to the interaction.
    attr_reader :max_attachment_size

    # @return [Array<Symbol>] the features of the guild where the interaction was initiated from, e.g. `:VERIFIED`.
    attr_reader :guild_features

    # @!visibility private
    def initialize(data, bot)
      @bot = bot
      @id = data[:id].to_i
      @application_id = data[:application_id].to_i
      @type = data[:type]
      @message = Interactions::Message.new(data[:message], @bot, self) if data[:message]
      @data = data[:data]
      @guild_id = data[:guild_id]&.to_i
      @guild = @guild_id ? @bot.guilds[@guild_id] : nil
      @channel_id = data[:channel_id]&.to_i
      @channel = @bot.ensure_channel(data[:channel], nil, true) if data[:channel]
      @user = if data[:member]
                data[:member][:guild_id] = @guild_id
                data[:member][:interaction] = self
                Discordrb::Member.new(data[:member], @guild, @bot)
              else
                @bot.ensure_user(data[:user], true)
              end
      @token = data[:token]
      @version = data[:version]
      @components = @data[:components]&.filter_map { |component| Components.from_data(component, @bot) } || []
      @application_permissions = Permissions.new(data[:app_permissions]) if data[:app_permissions]
      @user_locale = data[:locale]
      @guild_locale = data[:guild_locale]
      @context = data[:context]
      @max_attachment_size = data[:attachment_size_limit]
      @guild_features = data[:guild] ? data[:guild][:features]&.map(&:to_sym) : []
      @integration_owners = data[:authorizing_integration_owners]&.tap { |hash| hash.transform_values!(&:to_i) }
    end

    # Respond to the creation of this interaction. An interaction must be responded to or deferred,
    # The response may be modified with {Interaction#edit_response} or deleted with {Interaction#delete_response}.
    # Further messages can be sent with {Interaction#send_message}.
    # @param content [String] The content of the message.
    # @param tts [true, false]
    # @param embeds [Array<Hash, Webhooks::Embed>] The embeds for the message.
    # @param allowed_mentions [Hash, AllowedMentions] Mentions that can ping on this message.
    # @param flags [Integer] Message flags.
    # @param ephemeral [true, false] Whether this message should only be visible to the interaction initiator.
    # @param components [Array<#to_h>] An array of components.
    # @param attachments [Array<File, CloudAttachment>] Files that can be referenced in embeds and components via `attachment://file.png`.
    # @param has_components [true, false] Whether this message includes any V2 components. Enabling this disables sending content, polls, and embeds.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to this message.
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the method overwrite builder data.
    # @yieldparam view [Webhooks::View] A builder for creating interaction components.
    # @return [Interactions::Message] The message that was created.
    def respond(content: nil, tts: nil, embeds: nil, allowed_mentions: nil, flags: 0, ephemeral: nil, components: nil, attachments: nil, has_components: false, poll: nil)
      flags |= Message::FLAGS[:ephemeral] if ephemeral
      flags |= Message::FLAGS[:uikit_components] if has_components

      if block_given?
        builder = Discordrb::Webhooks::Builder.new
        view = Discordrb::Webhooks::View.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      else
        data = {
          content: content,
          embeds: embeds&.map(&:to_h),
          allowed_mentions: allowed_mentions&.to_h,
          poll: poll&.to_h
        }
      end

      callback = {
        with_response: true,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        type: CALLBACK_TYPES[:channel_message],
        data: {
          tts: tts,
          content: data[:content],
          embeds: data[:embeds],
          allowed_mentions: data[:allowed_mentions],
          flags: flags,
          components: components&.to_a || view&.to_a,
          poll: data[:poll],
          attachments: attachments&.any? ? [] : nil
        }.compact
      }

      response = @bot.http.create_interaction_response(@id, @token, **callback)
      Interactions::Message.new(response[:resource][:message], @bot, self)
    end

    # Defer an interaction, setting a temporary response that can be later overriden by {Interaction#send_message}.
    # This method is used when you want to use a single message for your response but require additional processing time, or to simply ack
    # an interaction so an error is not displayed.
    # @param flags [Integer] Message flags.
    # @param ephemeral [true, false] Whether this message should only be visible to the interaction initiator.
    # @return [nil]
    def defer(flags: 0, ephemeral: true)
      flags |= Message::FLAGS[:ephemeral] if ephemeral

      @bot.http.create_interaction_response(@id, @token, type: CALLBACK_TYPES[:deferred_message], data: { flags: flags })
      nil
    end

    # Defer an update to an interaction. This is can only currently used by Button interactions.
    def defer_update
      @bot.http.create_interaction_response(@id, @token, type: CALLBACK_TYPES[:deferred_update])
    end

    # Create a modal as a response.
    # @param title [String] The title of the modal being shown.
    # @param custom_id [String] The custom_id used to identify the modal and store data.
    # @param components [Array<Component, Hash>, nil] An array of components. These can be defined through the block as well.
    # @yieldparam [Discordrb::Webhooks::Modal] A builder for the modal's components.
    # @return [nil]
    def show_modal(title:, custom_id:, components: nil)
      if block_given? && !components
        modal_builder = Discordrb::Webhooks::Modal.new
        yield modal_builder

        components = modal_builder.to_a
      end

      callback = {
        type: CALLBACK_TYPES[:modal],
        data: {
          title: title,
          custom_id: custom_id,
          components: components.to_a
        }
      }

      @bot.http.create_interaction_response(@id, @token, **callback)
      nil
    end

    # Respond to the creation of this interaction. An interaction must be responded to or deferred,
    # The response may be modified with {Interaction#edit_response} or deleted with {Interaction#delete_response}.
    # Further messages can be sent with {Interaction#send_message}.
    # @param content [String] The content of the message.
    # @param tts [true, false]
    # @param embeds [Array<Hash, Webhooks::Embed>] The embeds for the message.
    # @param allowed_mentions [Hash, AllowedMentions] Mentions that can ping on this message.
    # @param flags [Integer] Message flags.
    # @param ephemeral [true, false] Whether this message should only be visible to the interaction initiator.
    # @param components [Array<#to_h>] An array of components.
    # @param attachments [Array<File, CloudAttachment>] Files that can be referenced in embeds and components via `attachment://file.png`.
    # @param has_components [true, false] Whether this message includes any V2 components. Enabling this disables sending content, polls, and embeds.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to this message.
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the method overwrite builder data.
    # @yieldparam view [Webhooks::View] A builder for creating interaction components.
    # @return [Interactions::Message] The message that was updated.
    def update_message(content: nil, tts: nil, embeds: nil, allowed_mentions: nil, flags: 0, ephemeral: nil, components: nil, attachments: nil, has_components: false, poll: nil)
      flags |= Message::FLAGS[:ephemeral] if ephemeral
      flags |= Message::FLAGS[:uikit_components] if has_components

      if block_given?
        builder = Discordrb::Webhooks::Builder.new
        view = Discordrb::Webhooks::View.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      else
        data = {
          content: content,
          embeds: embeds&.map(&:to_h),
          allowed_mentions: allowed_mentions&.to_h,
          poll: poll&.to_h
        }
      end

      callback = {
        with_response: true,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        type: CALLBACK_TYPES[:update_message],
        data: {
          tts: tts,
          content: data[:content],
          embeds: data[:embeds],
          allowed_mentions: data[:allowed_mentions],
          flags: flags,
          components: components&.to_a || view&.to_a,
          poll: data[:poll],
          attachments: attachments&.any? ? [] : nil
        }.compact
      }

      response = @bot.http.create_interaction_response(@id, @token, **callback)
      Interactions::Message.new(response[:resource][:message], @bot, self)
    end

    # Edit the original response to this interaction.
    # @param content [String] The content of the message.
    # @param embeds [Array<Hash, Webhooks::Embed>] The embeds for the message.
    # @param allowed_mentions [Hash, AllowedMentions] Mentions that can ping on this message.
    # @param flags [Integer] Message flags.
    # @param components [Array<#to_h>] An array of components.
    # @param attachments [Array<File, CloudAttachment>] Files that can be referenced in embeds and components via `attachment://file.png`.
    # @param has_components [true, false] Whether this message includes any V2 components. Enabling this disables sending content, polls, and embeds.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to this message.
    # @return [InteractionMessage] The updated response message.
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the method overwrite builder data.
    # @yieldparam view [Webhooks::View] A builder for creating interaction components.
    # @return [Interactions::Message] The message that was updated.
    def edit_response(content: nil, embeds: nil, allowed_mentions: nil, flags: 0, components: nil, attachments: nil, has_components: false, poll: nil)
      flags |= Message::FLAGS[:uikit_components] if has_components

      if block_given?
        builder = Discordrb::Webhooks::Builder.new
        view = Discordrb::Webhooks::View.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      else
        data = {
          content: content,
          embeds: embeds&.map(&:to_h),
          allowed_mentions: allowed_mentions&.to_h,
          poll: poll&.to_h
        }
      end

      callback = {
        content: data[:content],
        embeds: data[:embeds],
        allowed_mentions: data[:allowed_mentions],
        flags: flags,
        components: components&.to_a || view&.to_a,
        poll: data[:poll],
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } }
      }.compact

      response = @bot.http.edit_original_interaction_response(@application_id, @token, **callback)
      Interactions::Message.new(response, @bot, self)
    end

    # Delete the original interaction response.
    def delete_response
      @bot.http.delete_original_interaction_response(@application_id, @token)
      nil
    end

    # @param content [String] The content of the message.
    # @param tts [true, false]
    # @param embeds [Array<Hash, Webhooks::Embed>] The embeds for the message.
    # @param allowed_mentions [Hash, AllowedMentions] Mentions that can ping on this message.
    # @param flags [Integer] Message flags.
    # @param ephemeral [true, false] Whether this message should only be visible to the interaction initiator.
    # @param attachments [Array<File, CloudAttachment>] Files that can be referenced in embeds and components via `attachment://file.png`.
    # @param has_components [true, false] Whether this message includes any V2 components. Enabling this disables sending content, polls, and embeds.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to this message.
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the method overwrite builder data.
    # @yieldparam view [Webhooks::View] A builder for creating interaction components.
    # @return [Interactions::Message] The message that was created.
    def send_message(content: nil, embeds: nil, tts: false, allowed_mentions: nil, flags: 0, ephemeral: false, components: nil, attachments: nil, has_components: false, poll: nil)
      flags |= Message::FLAGS[:ephemeral] if ephemeral
      flags |= Message::FLAGS[:uikit_components] if has_components

      if block_given?
        builder = Discordrb::Webhooks::Builder.new
        view = Discordrb::Webhooks::View.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      else
        data = {
          content: content,
          embeds: embeds&.map(&:to_h),
          allowed_mentions: allowed_mentions&.to_h,
          poll: poll&.to_h
        }
      end

      callback = {
        wait: true,
        content: data[:content],
        embeds: data[:embeds],
        tts: tts,
        allowed_mentions: data[:allowed_mentions],
        flags: flags,
        components: components&.to_a || view&.to_a,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        poll: data[:poll]
      }.compact

      response = @bot.http.create_followup_message(@application_id, @token, **callback)
      Interactions::Message.new(response, @bot, self)
    end

    # @param message [String, Integer, InteractionMessage, Message] The message created by this interaction to be edited.
    # @param content [String] The message content.
    # @param embeds [Array<Hash, Webhooks::Embed>] The embeds for the message.
    # @param allowed_mentions [Hash, AllowedMentions] Mentions that can ping on this message.
    # @param attachments [Array<File, CloudAttachment>] Files that can be referenced in embeds via `attachment://file.png`.
    # @param flags [Integer] Message flags.
    # @param has_components [true, false] Whether this message includes any V2 components. Enabling this disables sending content, polls, and embeds.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to this message.
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the method overwrite builder data.
    # @yieldparam view [Webhooks::View] A builder for creating interaction components.
    # @return [Interactions::Message] The message that was edited.
    def edit_message(message, content: nil, embeds: nil, allowed_mentions: nil, components: nil, attachments: nil, flags: 0, has_components: false, poll: nil)
      flags |= Message::FLAGS[:uikit_components] if has_components

      if block_given?
        builder = Discordrb::Webhooks::Builder.new
        view = Discordrb::Webhooks::View.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      else
        data = {
          content: content,
          embeds: embeds&.map(&:to_h),
          allowed_mentions: allowed_mentions&.to_h,
          poll: poll&.to_h
        }
      end

      callback = {
        content: data[:content],
        embeds: data[:embeds],
        allowed_mentions: data[:allowed_mentions],
        components: components&.to_a || view&.to_a,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        flags: flags,
        poll: data[:poll]
      }.compact

      response = @bot.http.edit_followup_message(@application_id, @token, message.resolve_id, **callback)
      Interactions::Message.new(response, @bot, self)
    end

    # @param message [Integer, String, InteractionMessage, Message] The message created by this interaction to be deleted.
    def delete_message(message)
      @bot.http.delete_webhook_message(@application_id, @token, message.resolve_id)
      nil
    end

    # Show autocomplete choices as a response.
    # @param choices [Array<Hash>, Hash] Array of autocomplete choices to show the user.
    # @return [nil]
    def show_autocomplete_choices(choices)
      callback = {
        type: CALLBACK_TYPES[:autocomplete],
        data: {
          choices: choices.is_a?(Array) ? choices : choices.map { |name, value| { name:, value: } }
        }
      }

      @bot.http.create_interaction_response(@id, @token, **callback)
      nil
    end

    # Get the guild associated with the interaction.
    # @return [Guild, nil] This will be nil for interactions that occur in DM channels or guilds where the bot
    #   does not have the `bot` scope.
    def guild
      @guild ||= @bot.guild(@guild_id)
    end

    # Get an entity that can be used to modify the buttons on the message attached to the interaction.
    # @return [Components::Tree, nil] An entity that can be used to modify the interaction's buttons, or `nil`.
    def components_tree
      return unless @message&.components&.any?

      @components_tree ||= Components::Tree.new(self, @bot)
    end

    alias :component_tree :components_tree

    # Get the button component that triggered the interaction.
    # @return [Components::Button, nil] The button that triggered this interaction if applicable, otherwise `nil`.
    def button
      @type == TYPES[:component] ? get_component(@data[:custom_id]) : nil
    end

    # Get the text input components associated with the interaction.
    # @return [Array<TextInput>] The text input components associated with this interaction.
    def text_inputs
      @components.filter_map do |entity|
        entity.component if entity.is_a?(Components::Label) && entity.component.is_a?(Components::TextInput)
      end
    end

    # Get a component by its custom ID.
    # @param custom_id [String] the custom ID of the component to find.
    # @return [TextInput, Button, SelectMenu, Checkbox, ModalActionGroup, nil] The component associated with the custom ID, or `nil`.
    def get_component(custom_id)
      components = flatten_components((@message&.components || []) + @components)
      components.find { |component| component.respond_to?(:custom_id) && component.custom_id == custom_id }
    end

    # @return [true, false] whether the application was installed by the user who initiated this interaction.
    def user_integration?
      @integration_owners[:'1'] == @user.id
    end

    # @return [true, false] whether the application was installed by the guild where this interaction originates from.
    def guild_integration?
      @guild_id ? @integration_owners[:'0'] == @guild_id : false
    end

    private

    # Set builder defaults from parameters
    # @param builder [Discordrb::Webhooks::Builder]
    # @param content [String, nil]
    # @param embeds [Array<Hash, Discordrb::Webhooks::Embed>, nil]
    # @param allowed_mentions [AllowedMentions, Hash, nil]
    # @param poll [Poll, Poll::Builder, Hash, nil]
    def prepare_builder(builder, content, embeds, allowed_mentions, poll)
      builder.poll = poll
      builder.content = content
      builder.allowed_mentions = allowed_mentions
      embeds&.each { |embed| builder << embed }
    end

    # @!visibility private
    def flatten_components(components)
      components = components.flat_map do |item|
        case item
        when Components::ActionRow, Components::Container
          flatten_components(item.components)
        when Components::Label
          item.component
        when Components::OverflowMenu
          item.groups.flat_map(&:components)
        when Components::Section
          flatten_components([item.accessory])
        when Components::Collapsible
          flatten_components(item.groups.flat_map(&:components))
        else
          item.respond_to?(:custom_id) ? item : nil
        end
      end

      components.tap(&:compact!)
    end
  end

  # Classes specific to Interactions.
  module Interactions
    # A builder for defining slash commands options.
    class OptionBuilder
      # @!visibility private
      TYPES = {
        subcommand: 1,
        subcommand_group: 2,
        string: 3,
        integer: 4,
        boolean: 5,
        user: 6,
        channel: 7,
        role: 8,
        mentionable: 9,
        number: 10,
        attachment: 11
      }.freeze

      # @visibility private
      attr_reader :options
      alias :to_a :options

      # @!visibility private
      def initialize
        @options = []
      end

      # Add a subcommand.
      # @example
      #   bot.register_application_command(:test, 'Test command') do |command|
      #     command.subcommand(:echo) do |subcommand|
      #       subcommand.string('message', 'What to echo back', required: true)
      #     end
      #   end
      # @param name [String, Symbol] The 1-32 character name of the subcommand.
      # @param description [String] The 1-100 character description of the subcommand.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @yieldparam [OptionBuilder] An optional builder for adding command options.
      # @return [nil]
      def subcommand(
        name, description, name_localizations: nil, description_localizations: nil
      )
        builder = OptionBuilder.new
        yield builder if block_given?

        option(
          TYPES[:subcommand],
          name,
          description,
          options: builder.to_a,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a subcommand group.
      # @example
      #   bot.register_application_command(:test, 'Test command') do |command|
      #     command.subcommand_group(:fun) do |group|
      #       group.subcommand(:8ball) do |subcommand|
      #         subcommand.string(:question, 'What do you ask the mighty 8ball?')
      #       end
      #     end
      #   end
      # @param name [String, Symbol] The 1-32 character name of the subcommand group.
      # @param description [String] The 1-100 character description of the subcommand group.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @yieldparam [OptionBuilder] A builder for adding subcommands.
      # @return [nil]
      def subcommand_group(
        name, description, name_localizations: nil, description_localizations: nil
      )
        yield((builder = OptionBuilder.new))

        option(
          TYPES[:subcommand_group],
          name,
          description,
          options: builder.to_a,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a string option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param min [Integer, nil] The minimum amount of characters the user must input.
      # @param max [Integer, nil] The maximum amount of characters that the user can input.
      # @param choices [Hash, Array<Hash>, nil] The options that the user can choose from. Can be
      #   a hash mapping choice names to the value for said choice, or a list of raw choices.
      # @param autocomplete [true, false] Whether or not the option can dynamically show choices.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def string(
        name, description, required: nil, min: nil, max: nil, choices: nil,
        autocomplete: nil, name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:string],
          name,
          description,
          required: required,
          min_length: min,
          max_length: max,
          choices: choices,
          autocomplete: autocomplete,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add an integer option (`-2^53+1` to `2^53-1`).
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param min [Integer, nil] The minimum integer value that the option will allow.
      # @param max [Integer, nil] The maximum integer value that the option will allow.
      # @param choices [Hash, Array<Hash>, nil] The options that the user can choose from. Can be
      #   a hash mapping choice names to the value for said choice, or a list of raw choices.
      # @param autocomplete [true, false] Whether or not the option can dynamically show choices.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def integer(
        name, description, required: nil, min: nil, max: nil, choices: nil,
        autocomplete: nil, name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:integer],
          name,
          description,
          required: required,
          min_value: min,
          max_value: max,
          choices: choices,
          autocomplete: autocomplete,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a boolean option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def boolean(
        name, description, required: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:boolean],
          name,
          description,
          required: required,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a {User user} option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def user(
        name, description, required: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:user],
          name,
          description,
          required: required,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a {Channel channel} option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param types [Array<Integer, Symbol>, nil] The channel types to restrict the channels to.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def channel(
        name, description, required: nil, types: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:channel],
          name,
          description,
          required: required,
          channel_types: types,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a {Role role} option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def role(
        name, description, required: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:role],
          name,
          description,
          required: required,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a {Role role} **and** {User user} option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def mentionable(
        name, description, required: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:mentionable],
          name,
          description,
          required: required,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      # Add a double option (`-2^53` to `2^53`).
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param min [Integer, Float, nil] The minimum double value that the option will allow.
      # @param max [Integer, Float, nil] The maximum double value that the option will allow.
      # @param choices [Hash, Array<Hash>, nil] The options that the user can choose from. Can be
      #   a hash mapping choice names to the value for said choice, or a list of raw choices.
      # @param autocomplete [true, false] Whether or not the option can dynamically show choices.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def number(
        name, description, required: nil, min: nil, max: nil, choices: nil,
        autocomplete: nil, name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:number],
          name,
          description,
          required: required,
          min_value: min&.to_f,
          max_value: max&.to_f,
          choices: choices,
          autocomplete: autocomplete,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      alias :double :number

      # Add a {Attachment file upload} option.
      # @param name [String, Symbol] The 1-32 character name of the option.
      # @param description [String] The 1-100 character description of the option.
      # @param required [true, false] Whether or not the user must provide a value.
      # @param types [Array<String, Symbol>] The dot-prefixed file extensions or file
      #   groups to restrict the option to. This restriction is **only** a client-side check.
      # @param name_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized names.
      # @param description_localizations [Hash, #to_h, nil] A mapping of locale identifiers to localized descriptions.
      # @return [nil]
      def attachment(
        name, description, required: nil, types: nil,
        name_localizations: nil, description_localizations: nil
      )
        option(
          TYPES[:attachment],
          name,
          description,
          required: required,
          file_types: types,
          name_localizations: name_localizations,
          description_localizations: description_localizations
        )
      end

      private

      # Add an option.
      # @param type [Integer]
      # @param name [String, Symbol]
      # @param description [String]
      # @param required [true, false, nil]
      # @param min_value [Integer, Float, nil]
      # @param max_value [Integer, Float, nil]
      # @param min_length [Integer, nil]
      # @param max_length [Integer, nil]
      # @param channel_types [Array<Integer Symbol, String>, nil]
      # @param autocomplete [true, false, nil]
      # @param name_localizations [Hash, #to_h, nil]
      # @param description_localizations [Hash, #to_h, nil]
      # @param file_types [Array<String, Symbol>, nil]
      # @return [nil]
      def option(
        type, name, description, required: nil, choices: nil, options: nil, min_value: nil,
        max_value: nil, min_length: nil, max_length: nil, channel_types: nil, autocomplete: nil,
        name_localizations: nil, description_localizations: nil, file_types: nil
      )
        @options << {
          name: name,
          description: description,
          type: type,
          required: required,
          choices: choices.is_a?(Hash) ? choices.map { |key, value| { name: key, value: value } } : choices,
          options: options,
          min_value: min_value,
          max_value: max_value,
          min_length: min_length,
          max_length: max_length,
          channel_types: channel_types&.map { |type| type.is_a?(Numeric) ? type : Channel::TYPES[type.to_sym] },
          autocomplete: autocomplete,
          file_types: file_types,
          name_localizations: name_localizations&.to_h,
          description_localizations: description_localizations&.to_h
        }.compact

        nil
      end
    end

    # A message partial for interactions.
    class Message < Discordrb::Message
      # @!visibility private
      def initialize(data, bot, interaction)
        super(data, bot)

        @interaction = interaction
      end

      # Respond to the message.
      # @see Interaction#send_message
      # @return [Message]
      def respond(...)
        @interaction.send_message(...)
      end

      # Delete the message.
      # @return [nil]
      def delete
        @interaction.delete_message(@id)
      end

      # Edit the message's data.
      # @see Interaction#edit_message
      # @return [Message]
      def edit(...)
        @interaction.edit_message(@id, ...)
      end
    end

    # Supplemental metadata about an interaction.
    class Metadata
      include Snowflake

      # @return [Integer] the type of the interaction.
      attr_reader :type

      # @return [User] the user that initiated the interaction.
      attr_reader :user

      # @return [User, nil] the user that the command was ran on.
      attr_reader :target_user

      # @return [Integer, nil] the ID of the message the command was ran on.
      attr_reader :target_message_id

      # @return [Metadata, nil] the metadata for the interaction that opened the modal.
      attr_reader :triggering_metadata

      # @return [Integer, nil] the ID of the message that contained the interactive message component.
      attr_reader :interacted_message_id

      # @return [Integer, nil] the ID the original response message; only present on follow-up messages.
      attr_reader :original_response_message_id

      # @!visibility private
      def initialize(data, message, bot)
        @bot = bot
        @message = message
        @id = data[:id].to_i
        @type = data[:type]
        @user = bot.ensure_user(data[:user]) if data[:user]
        @target_user = bot.ensure_user(data[:target_user]) if data[:target_user]
        @target_message_id = data[:target_message_id]&.to_i
        @triggering_metadata = Metadata.new(data[:triggering_interaction_metadata], @message, @bot) if data[:triggering_interaction_metadata]
        @interacted_message_id = data[:interacted_message_id]&.to_i
        @original_response_message_id = data[:original_response_message_id]&.to_i
        @integration_owners = data[:authorizing_integration_owners]&.tap { |hash| hash.transform_values!(&:to_i) }
      end

      # Check if the interaction was triggered by a user by installed the application.
      # @return [true, false] whether or not the application was installed by the user
      #   who initiated this interaction.
      def user_integration?
        @integration_owners[:'1'] == @user.id
      end

      # Check if the interaction was triggered by a guild by installed the application.
      # @return [true, false] whether or not the application was installed by the guild
      #   where this interaction originates from.
      def guild_integration?
        @integration_owners[:'0'] == @message.channel.guild_id
      end

      # Attempt to fetch the target message of the interaction.
      # @return [Message, nil] the target message of the interaction, or `nil` if it couldn't be found.
      def target_message
        return unless @target_message_id

        @target_message ||= @message.channel.message(@target_message_id)
      end

      # Attempt to fetch the message that contained the interatctive component.
      # @return [Message, nil] the interacted message with the component, or `nil` if it couldn't be found.
      def interacted_message
        return unless @interacted_message_id

        @interacted_message ||= @message.channel.message(@interacted_message_id)
      end

      # Attempt to fetch the original response message of the interaction.
      # @return [Message, nil] the original response message of the interaction, or `nil` if it couldn't be found.
      def original_response_message
        return unless @original_response_message_id

        @original_response_message ||= @message.channel.message(@original_response_message_id)
      end

      # @!method command?
      #  @return [true, false] whether or not the interaction metadata is for an application command.
      # @!method component?
      #  @return [true, false] whether or not the interaction metadata is for a message component.
      # @!method modal_submit?
      #  @return [true, false] whether or not the interaction metadata is for a modal submission.
      Interaction::TYPES.each do |name, value|
        define_method("#{name}?") { @type == value }
      end

      # @!visibility private
      def inspect
        "<Interactions::Metadata id=#{@id} type=#{@type}>"
      end
    end
  end
end
