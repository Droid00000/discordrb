# frozen_string_literal: true

module Discordrb
  # Base class for interaction objects.
  class Interaction
    include Snowflake

    # Interaction types.
    # @see https://discord.com/developers/interactions/receiving-and-responding#interaction-object-interaction-type
    TYPES = {
      ping: 1,
      command: 2,
      component: 3,
      autocomplete: 4,
      modal_submit: 5
    }.freeze

    # Interaction response types.
    # @see https://discord.com/developers/interactions/receiving-and-responding#interaction-response-object-interaction-callback-type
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
    # @see https://discord.com/developers/resources/application#application-object-application-integration-types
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

    # @return [Array<Components>] the modal components associated with the interaction.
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
      @component_mapping = nil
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
      @integration_owners = data[:authorizing_integration_owners]&.transform_values!(&:to_i) || {}
    end

    # ########  ######## ######## ######## ########
    # ##     ## ##       ##       ##       ##     ##
    # ##     ## ##       ##       ##       ##     ##
    # ##     ## ######   ######   ######   ########
    # ##     ## ##       ##       ##       ##   ##
    # ##     ## ##       ##       ##       ##    ##
    # ########  ######## ##       ######## ##     ##

    # @!group Deferring

    # Defer the component interaction. This is similar to {#defer}, with the main differences being that this method
    #   can only be used for interactions that originate from a component, or for a modal that was triggered by a component.
    #   Additionally, the user does not see any kind of loading or "thinking" state when this method is utilized.
    # @return [nil]
    def defer_update
      @bot.http.create_interaction_response(@id, @token, type: CALLBACK_TYPES[:deferred_update])
      nil
    end

    # Defer the interaction. This will show a `#{bot_name} is thinking...` message on Discord and give you 15
    #   minutes to {#edit_response respond} to the interaction. Note that if you use this method, you will no longer
    #   be able to respond to the interaction by {#show_modal displaying a modal} due to a Discord limitation.
    # @param flags [Integer, nil] The flags to set for the interaction response. Only `:ephemeral` (**1 << 6**), is supported.
    # @param ephemeral [true, false, nil] Whether the interaction response should only be visible to the invoking user.
    # @return [nil]
    def defer(flags: nil, ephemeral: true)
      flags = ((flags || 0) | Message::FLAGS[:ephemeral]) if ephemeral

      @bot.http.create_interaction_response(@id, @token, type: CALLBACK_TYPES[:deferred_message], data: { flags: flags })
      nil
    end

    # @!endgroup

    # ########  ########  ######  ########   #######  ##    ## ########
    # ##     ## ##       ##    ## ##     ## ##     ## ###   ## ##     ##
    # ##     ## ##       ##       ##     ## ##     ## ####  ## ##     ##
    # ########  ######    ######  ########  ##     ## ## ## ## ##     ##
    # ##   ##   ##             ## ##        ##     ## ##  #### ##     ##
    # ##    ##  ##       ##    ## ##        ##     ## ##   ### ##     ##
    # ##     ## ########  ######  ##         #######  ##    ## ########

    # @!group Responding

    # Retrieve the original response to the interaction.
    # @return [Interactions::Message] The original response to the interaction.
    def original_response
      data = @bot.http.get_original_interaction_response(@application_id, @token)
      Interactions::Message.new(data, @bot, self)
    end

    # Respond to the interaction with a modal. Once you {#defer defer} an interaction, you
    #   can no longer respond to it with a modal.
    # @param title [String] The 1-45 character title of the modal.
    # @param custom_id [String] The 1-100 character developer defined identifier of the modal.
    # @param components [Modal, Array<#to_h>, nil] The modal components that should be displayed in the modal.
    #   Can also be provided via the builder.
    # @yieldparam builder [Webhooks::Modal] An optional modal builder. Arguments passed to the builder overwrite method data.
    # @return [nil]
    def show_modal(title:, custom_id:, components: nil)
      if block_given?
        yield((builder = Discordrb::Webhooks::Modal.new))
      end

      data = {
        type: CALLBACK_TYPES[:modal],
        data: {
          title: title,
          custom_id: custom_id,
          components: builder&.to_a || components.to_a
        }
      }

      @bot.http.create_interaction_response(@id, @token, **data)
      nil
    end

    # Delete the message that was the initial response to the interaction.
    # @return [nil]
    def delete_response
      @bot.http.delete_original_interaction_response(@application_id, @token)
      nil
    end

    # Respond to the interaction with a message. You must respond to an interaction within three seconds of its creation.
    #   If you need extra processing time, please {#defer defer} (or {#defer_update} for component interactions) the interaction.
    #   Note that you can also respond to an interaction by {#show_modal displaying a modal}.
    # @param content [String, nil] The content of the message. Should not be longer than 2000 characters.
    # @param tts [true, false, nil] Whether or not the message should be sent using Discord text-to-speech.
    # @param allowed_mentions [Hash, AllowedMentions, nil] The mentions that are allowed to ping on the message.
    # @param embeds [Array<Hash, Webhooks::EmbedBuilder>, nil] The rich embeds that should be attached to the message.
    # @param ephemeral [true, false, nil] Whether the interaction response should only be visible to the invoking user.
    # @param components [View, Array<#to_h>, nil] The message components to associate with the message. Can also be provided via the builder.
    # @param attachments [Array<File, Attachment, #read, CloudAttachment>, nil] The files that should be attached to the message.
    # @param has_components [true, false, nil] Whether the message contains any component that requires the `:uikit_components` message flag.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to the message.
    # @param flags [Integer, nil] The flags for the message. Only the following flags are currently supported:
    #   - `suppress_embeds` (**1 << 2**)
    #   - `ephemeral` (**1 << 6**)
    #   - `suppress_notifications` (**1 << 12**)
    #   - `voice_message` (**1 << 13**)
    #   - `uikit_components` (**1 << 15**)
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the builder overwrite method data.
    # @yieldparam view [Webhooks::View] An optional component builder. Arguments passed to the builder overwrite method data.
    # @return [Interactions::Message] The message that was created by responding to the interaction.
    def respond(
      content: nil, tts: nil, allowed_mentions: nil, embeds: nil, flags: nil,
      ephemeral: nil, components: nil, attachments: nil, has_components: nil,
      poll: nil
    )
      if block_given?
        view = Discordrb::Webhooks::View.new
        builder = Discordrb::Webhooks::Builder.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      end

      flags = ((flags || 0) | Message::FLAGS[:ephemeral]) if ephemeral
      flags = ((flags || 0) | Message::FLAGS[:uikit_components]) if has_components

      data = {
        with_response: true,
        type: CALLBACK_TYPES[:channel_message],
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        data: {
          tts: tts,
          content: data ? data[:content] : content,
          embeds: data ? data[:embeds] : embeds&.map(&:to_h),
          allowed_mentions: data ? data[:allowed_mentions] : allowed_mentions&.to_h,
          flags: flags,
          poll: data ? data[:poll] : poll&.to_h,
          attachments: attachments&.any? ? [] : nil,
          components: components&.to_a || view&.to_a
        }.compact
      }

      response = @bot.http.create_interaction_response(@id, @token, **data)
      Discordrb::Interactions::Message.new(response[:resource][:message], @bot, self)
    end

    # Edit the message that was the initial response to the interaction. Once you {#defer defer} an interaction, you may use this
    #   method to edit the <br> message that has the `#{bot_name} is thinking...` placeholder. Note that you cannot change the ephemerality
    #   of an interaction after you {#defer defer} it.
    # @param content [String, nil] The content of the message. Should not be longer than 2000 characters.
    # @param allowed_mentions [Hash, AllowedMentions, nil] The mentions that are allowed to ping on the message.
    # @param embeds [Array<Hash, Webhooks::EmbedBuilder>, nil] The rich embeds that should be attached to the message.
    # @param components [View, Array<#to_h>, nil] The message components to associate with the message. Can also be provided via the builder.
    # @param attachments [Array<File, Attachment, #read, CloudAttachment>, nil] The files that should be attached to the message.
    # @param has_components [true, false, nil] Whether the message contains any component that requires the `:uikit_components` message flag.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to the message.
    # @param flags [Integer, nil] The flags for the message. Only the following flags are currently supported:
    #   - `suppress_embeds` (**1 << 2**)
    #   - `suppress_notifications` (**1 << 12**)
    #   - `voice_message` (**1 << 13**)
    #   - `uikit_components` (**1 << 15**)
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the builder overwrite method data.
    # @yieldparam view [Webhooks::View] An optional component builder. Arguments passed to the builder overwrite method data.
    # @return [Interactions::Message] The message that was modified.
    def edit_response(
      content: nil, allowed_mentions: nil, embeds: nil, flags: nil,
      components: nil, attachments: nil, has_components: nil, poll: nil
    )
      if block_given?
        view = Discordrb::Webhooks::View.new
        builder = Discordrb::Webhooks::Builder.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      end

      flags = ((flags || 0) | Message::FLAGS[:uikit_components]) if has_components

      data = {
        content: data ? data[:content] : content,
        embeds: data ? data[:embeds] : embeds&.map(&:to_h),
        allowed_mentions: data ? data[:allowed_mentions] : allowed_mentions&.to_h,
        flags: flags,
        components: components&.to_a || view&.to_a,
        poll: data ? data[:poll] : poll&.to_h,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } }
      }.compact

      response = @bot.http.edit_original_interaction_response(@application_id, @token, **data)
      Discordrb::Interactions::Message.new(response, @bot, self)
    end

    # Edit the message that the interacted component was attached to. This can also be used if the
    #   interaction is a `:modal_submit` **and** the modal was displayed by clicking on a message component.
    # @param content [String, nil] The content of the message. Should not be longer than 2000 characters.
    # @param allowed_mentions [Hash, AllowedMentions, nil] The mentions that are allowed to ping on the message.
    # @param embeds [Array<Hash, Webhooks::EmbedBuilder>, nil] The rich embeds that should be attached to the message.
    # @param components [View, Array<#to_h>, nil] The message components to associate with the message. Can also be provided via the builder.
    # @param attachments [Array<File, Attachment, #read, CloudAttachment>, nil] The files that should be attached to the message.
    # @param has_components [true, false, nil] Whether the message contains any component that requires the `:uikit_components` message flag.
    # @param flags [Integer, nil] The flags for the message. Only the following flags are currently supported:
    #   - `suppress_embeds` (**1 << 2**)
    #   - `suppress_notifications` (**1 << 12**)
    #   - `uikit_components` (**1 << 15**)
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the builder overwrite method data.
    # @yieldparam view [Webhooks::View] An optional component builder. Arguments passed to the builder overwrite method data.
    # @return [Interactions::Message] The message that was modified.
    def update_message(
      content: nil, allowed_mentions: nil, embeds: nil,
      flags: nil, components: nil, attachments: nil, has_components: nil
    )
      if block_given?
        view = Discordrb::Webhooks::View.new
        builder = Discordrb::Webhooks::Builder.new

        prepare_builder(builder, content, embeds, allowed_mentions, nil)
        yield(builder, view)
        data = builder.to_json_hash
      end

      flags = ((flags || 0) | Message::FLAGS[:uikit_components]) if has_components

      data = {
        with_response: true,
        type: CALLBACK_TYPES[:update_message],
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        data: {
          content: data ? data[:content] : content,
          embeds: data ? data[:embeds] : embeds&.map(&:to_h),
          allowed_mentions: data ? data[:allowed_mentions] : allowed_mentions&.to_h,
          flags: flags,
          attachments: attachments&.any? ? [] : nil,
          components: components&.to_a || view&.to_a
        }.compact
      }

      response = @bot.http.create_interaction_response(@id, @token, **data)
      Discordrb::Interactions::Message.new(response[:resource][:message], @bot, self)
    end

    # @!endgroup

    # ########  #######  ##       ##        #######  ##     ## ##     ## ########
    # ##       ##     ## ##       ##       ##     ## ##     ## ##     ## ##     ##
    # ##       ##     ## ##       ##       ##     ## ##     ## ##     ## ##     ##
    # ######   ##     ## ##       ##       ##     ## ##  #  ## ##     ## ########
    # ##       ##     ## ##       ##       ##     ## ## ### ## ##     ## ##
    # ##       ##     ## ##       ##       ##     ## ###   ### ##     ## ##
    # ##        #######  ######## ########  #######  ##     ##  #######  ##

    # @!group Followup Messages

    # Delete a message associated with the interaction. This can be used for deleting followup messages, but you can also
    #   use it to delete other messages that happen to be associated with an interaction. This method should generally be preferred over
    #   other means of deleting a message as it doesn't have the same rate-limits that apply when deleting a message through other means.
    # @param message [Interactions::Message, Message, Integer, String] The message associated with the interaction to delete.
    # @return [nil]
    def delete_message(message)
      @bot.http.delete_webhook_message(@application_id, @token, message.resolve_id)
      nil
    end

    # Send a followup message to the interaction. This will be a new message seperate from the original interaction response.
    #   If the interaction was initiated from a user-install context and isn't installed to a guild, you will be limited to sending
    #   up-to only five followup messages.
    # @param content [String, nil] The content of the message. Should not be longer than 2000 characters.
    # @param tts [true, false, nil] Whether or not the message should be sent using Discord text-to-speech.
    # @param allowed_mentions [Hash, AllowedMentions, nil] The mentions that are allowed to ping on the message.
    # @param embeds [Array<Hash, Webhooks::EmbedBuilder>, nil] The rich embeds that should be attached to the message.
    # @param ephemeral [true, false, nil] Whether the interaction response should only be visible to the invoking user.
    # @param components [View, Array<#to_h>, nil] The message components to associate with the message. Can also be provided via the builder.
    # @param attachments [Array<File, Attachment, #read, CloudAttachment>, nil] The files that should be attached to the message.
    # @param has_components [true, false, nil] Whether the message contains any component that requires the `:uikit_components` message flag.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to the message.
    # @param flags [Integer, nil] The flags for the message. Only the following flags are currently supported:
    #   - `suppress_embeds` (**1 << 2**)
    #   - `ephemeral` (**1 << 6**)
    #   - `suppress_notifications` (**1 << 12**)
    #   - `voice_message` (**1 << 13**)
    #   - `uikit_components` (**1 << 15**)
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the builder overwrite method data.
    # @yieldparam view [Webhooks::View] An optional component builder. Arguments passed to the builder overwrite method data.
    # @return [Interactions::Message] The followup message that was created.
    def send_message(
      content: nil, tts: nil, allowed_mentions: nil, embeds: nil, flags: nil,
      ephemeral: nil, components: nil, attachments: nil, has_components: nil,
      poll: nil
    )
      if block_given?
        view = Discordrb::Webhooks::View.new
        builder = Discordrb::Webhooks::Builder.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      end

      flags = ((flags || 0) | Message::FLAGS[:ephemeral]) if ephemeral
      flags = ((flags || 0) | Message::FLAGS[:uikit_components]) if has_components

      data = {
        content: data ? data[:content] : content,
        embeds: data ? data[:embeds] : embeds&.map(&:to_h),
        tts: tts,
        allowed_mentions: data ? data[:allowed_mentions] : allowed_mentions&.to_h,
        flags: flags,
        components: components&.to_a || view&.to_a,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        poll: data ? data[:poll] : poll&.to_h
      }.compact

      response = @bot.http.create_followup_message(@application_id, @token, **data)
      Discordrb::Interactions::Message.new(response, @bot, self)
    end

    # Edit a message associated with the interaction. This can be used for editing followup messages, but you can also
    #   use it to edit other messages that happen to be associated with an interaction. This method should generally be preferred over
    #   other means of editing a message as it doesn't have the same rate-limits that apply when editing a message through other means.
    # @param content [String, nil] The content of the message. Should not be longer than 2000 characters.
    # @param allowed_mentions [Hash, AllowedMentions, nil] The mentions that are allowed to ping on the message.
    # @param embeds [Array<Hash, Webhooks::EmbedBuilder>, nil] The rich embeds that should be attached to the message.
    # @param components [View, Array<#to_h>, nil] The message components to associate with the message. Can also be provided via the builder.
    # @param attachments [Array<File, Attachment, #read, CloudAttachment>, nil] The files that should be attached to the message.
    # @param has_components [true, false, nil] Whether the message contains any component that requires the `:uikit_components` message flag.
    # @param poll [Hash, Poll::Builder, Poll, nil] The poll that should be attached to the message.
    # @param flags [Integer, nil] The flags for the message. Only the following flags are currently supported:
    #   - `suppress_embeds` (**1 << 2**)
    #   - `suppress_notifications` (**1 << 12**)
    #   - `uikit_components` (**1 << 15**)
    # @yieldparam builder [Webhooks::Builder] An optional message builder. Arguments passed to the builder overwrite method data.
    # @yieldparam view [Webhooks::View] An optional component builder. Arguments passed to the builder overwrite method data.
    # @return [Interactions::Message] The message associated with the interaction that was modified.
    def edit_message(
      message, content: nil, allowed_mentions: nil, embeds: nil,
      flags: nil, components: nil, attachments: nil, has_components: nil,
      poll: nil
    )
      if block_given?
        view = Discordrb::Webhooks::View.new
        builder = Discordrb::Webhooks::Builder.new

        prepare_builder(builder, content, embeds, allowed_mentions, poll)
        yield(builder, view)
        data = builder.to_json_hash
      end

      id = message.resolve_id
      flags = ((flags || 0) | Message::FLAGS[:uikit_components]) if has_components

      data = {
        flags: flags,
        content: data ? data[:content] : content,
        embeds: data ? data[:embeds] : embeds&.map(&:to_h),
        poll: data ? data[:poll] : poll&.to_h,
        allowed_mentions: data ? data[:allowed_mentions] : allowed_mentions&.to_h,
        files: attachments&.map { |file| file.is_a?(Hash) ? file : { file: file } },
        components: components&.to_a || view&.to_a
      }.compact

      response = @bot.http.edit_followup_message(@application_id, @token, id, **data)
      Discordrb::Interactions::Message.new(response, @bot, self)
    end

    # @!endgroup

    #  ######   #######  ##     ## ########   #######  ##    ## ######## ##    ## ########  ######
    # ##    ## ##     ## ###   ### ##     ## ##     ## ###   ## ##       ###   ##    ##    ##    ##
    # ##       ##     ## #### #### ##     ## ##     ## ####  ## ##       ####  ##    ##    ##
    # ##       ##     ## ## ### ## ########  ##     ## ## ## ## ######   ## ## ##    ##     ######
    # ##       ##     ## ##     ## ##        ##     ## ##  #### ##       ##  ####    ##          ##
    # ##    ## ##     ## ##     ## ##        ##     ## ##   ### ##       ##   ###    ##    ##    ##
    #  ######   #######  ##     ## ##         #######  ##    ## ######## ##    ##    ##     ######

    # @!group Components

    # Get an entity that can be used to modify the components on the message associated
    #   with the interaction.
    # @return [Components::Tree, nil] An entity that can be used to modify the components
    #   con the message associated with the ineraction, or `nil`.
    def components_tree
      return unless @message&.components&.any?

      @components_tree ||= Components::Tree.new(self, @bot)
    end

    alias :component_tree :components_tree

    # Get the component that triggered the interaction.
    # @return [Components, nil] The component which triggered the interaction, or `nil`.
    def component
      @type == TYPES[:component] ? find_component(@data[:custom_id]) : nil
    end

    # Get a component by its custom ID.
    # @param custom_id [String] the custom ID of the component to find.
    # @return [Components, nil] The component that's associated with the custom ID, or `nil`.
    def find_component(custom_id)
      @component_mapping ||= flatten_components((@components += @message&.components || []))
      @component_mapping.find { |component| component.custom_id == custom_id }
    end

    # @!endgroup

    # ######## ##    ## ######## ########  ######  ########     ###    ######## ####  #######  ##    ##
    #    ##    ###   ##    ##    ##       ##    ## ##     ##   ## ##      ##     ##  ##     ## ###   ##
    #    ##    ####  ##    ##    ##       ##       ##     ##  ##   ##     ##     ##  ##     ## ####  ##
    #    ##    ## ## ##    ##    ######   ##  #### ########  ##     ##    ##     ##  ##     ## ## ## ##
    #    ##    ##  ####    ##    ##       ##    ## ##   ##   #########    ##     ##  ##     ## ##  ####
    #    ##    ##   ###    ##    ##       ##    ## ##    ##  ##     ##    ##     ##  ##     ## ##   ###
    # ######## ##    ##    ##    ########  ######  ##     ## ##     ##    ##    ####  #######  ##    ##

    #  #######   ##     ##  ##    ## ######## ########   ######
    # ##     ##  ##     ##  ###   ## ##       ##     ## ##    ##
    # ##     ##  ##     ##  ####  ## ##       ##     ## ##
    # ##     ##  ##  #  ##  ## ## ## ######   ########   ######
    # ##     ##  ## ### ##  ##  #### ##       ##   ##         ##
    # ##     ##  ###   ###  ##   ### ##       ##    ##  ##    ##
    #  #######   ##     ##  ##    ## ######## ##     ##  ######

    # @!group Integration Owners

    # Check if the interaction was triggered by a user that installed the application.
    # @return [true, false] whether or not the application was installed by the user who
    #   initiated the interaction.
    def user_integration?
      @integration_owners[:'1'] == @user.id
    end

    # Check if the interaction was triggered by a guild that installed the application.
    # @return [true, false] whether or not the application was installed by the guild where
    #   the interaction originates from.
    def guild_integration?
      @guild_id ? @integration_owners[:'0'] == @guild_id : false
    end

    # @!endgroup

    # Get the guild associated with the interaction.
    # @return [Guild, nil] The guild that the interaction originated from. This will be
    #   `nil` for interactions that occur in DM channels or guilds where the bot was not
    #   added with the `bot` OAuth2 scope.
    def guild
      @guild ||= @bot.guild(@guild_id)
    end

    #  ####  ###   ## ######## ######## ########  ##    ##    ###    ##        ######
    #   ##   ###   ##    ##    ##       ##     ## ###   ##   ## ##   ##       ##    ##
    #   ##   ####  ##    ##    ##       ##     ## ####  ##  ##   ##  ##       ##
    #   ##   ## ## ##    ##    ######   ########  ## ## ## ##     ## ##        ######
    #   ##   ##  ####    ##    ##       ##   ##   ##  #### ######### ##             ##
    #   ##   ##   ###    ##    ##       ##    ##  ##   ### ##     ## ##       ##    ##
    #  ####  ##    ##    ##    ######## ##     ## ##    ## ##     ## ########  ######

    # @!visibility private
    def show_autocomplete_choices(choices)
      if choices.is_a?(Hash)
        choices = choices.map { |name, value| { name:, value: } }
      end

      data = {
        type: CALLBACK_TYPES[:autocomplete],
        data: {
          choices: choices
        }
      }

      @bot.http.create_interaction_response(@id, @token, **data)
      nil
    end

    private

    # Set builder defaults from parameters.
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

      # Check if the interaction was triggered by a user that installed the application.
      # @return [true, false] whether or not the application was installed by the user
      #   who initiated the interaction.
      def user_integration?
        @integration_owners[:'1'] == @user.id
      end

      # Check if the interaction was triggered by a guild that installed the application.
      # @return [true, false] whether or not the application was installed by the guild
      #   where the interaction originates from.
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
