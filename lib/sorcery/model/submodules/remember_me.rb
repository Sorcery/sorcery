# frozen_string_literal: true

module Sorcery
  module Model
    module Submodules
      # The Remember Me submodule takes care of setting the user's cookie so that he will
      # be automatically logged in to the site on every visit,
      # until the cookie expires.
      module RememberMe
        def self.included(base)
          base.sorcery_config.class_eval do
            attr_accessor :remember_me_token_attribute_name,              # the attribute in the model class.
                          :remember_me_token_expires_at_attribute_name,   # the expires attribute in the model class.
                          :remember_me_token_persist_globally,            # persist a single token globally for all logins/logouts (supporting multiple simultaneous browsers)
                          :remember_me_for                                # how long in seconds to remember.
          end

          base.sorcery_config.instance_eval do
            @defaults.merge!(:@remember_me_token_attribute_name => :remember_me_token,
                             :@remember_me_token_expires_at_attribute_name => :remember_me_token_expires_at,
                             :@remember_me_token_persist_globally => false,
                             :@remember_me_for => 7 * 60 * 60 * 24)

            reset!
          end

          base.send(:include, InstanceMethods)
          base.sorcery_config.after_config << :define_remember_me_fields

          base.extend(ClassMethods)
        end

        module ClassMethods
          protected

          def define_remember_me_fields
            sorcery_adapter.define_field sorcery_config.remember_me_token_attribute_name, String
            sorcery_adapter.define_field sorcery_config.remember_me_token_expires_at_attribute_name, Time
          end
        end

        module InstanceMethods
          # You shouldn't really use this one yourself - it's called by the controller's 'remember_me!' method.
          def remember_me!
            config = sorcery_config

            update_options = { config.remember_me_token_expires_at_attribute_name => Time.current + config.remember_me_for }

            # An expired token must never be reused, otherwise extending the expiration would revive old cookies.
            unless config.remember_me_token_persist_globally && valid_remember_me_token?
              update_options[config.remember_me_token_attribute_name] = TemporaryToken.generate_random_token
            end

            sorcery_adapter.update_attributes(update_options)
          end

          def has_remember_me_token?
            send(sorcery_config.remember_me_token_attribute_name).present?
          end

          # Whether the user has a token that can still be used to log in.
          # As with other Sorcery tokens, a token without an expiration date doesn't expire.
          def valid_remember_me_token?
            return false unless has_remember_me_token?

            expires_at = send(sorcery_config.remember_me_token_expires_at_attribute_name)
            expires_at.nil? || Time.current < expires_at
          end

          # You shouldn't really use this one yourself - it's called by the controller's 'forget_me!' method.
          # We only clear the token value if remember_me_token_persist_globally = true.
          def forget_me!
            sorcery_config.remember_me_token_persist_globally || force_forget_me!
          end

          # You shouldn't really use this one yourself - it's called by the controller's 'force_forget_me!' method.
          def force_forget_me!
            config = sorcery_config
            sorcery_adapter.update_attributes(config.remember_me_token_attribute_name => nil,
                                              config.remember_me_token_expires_at_attribute_name => nil)
          end
        end
      end
    end
  end
end
