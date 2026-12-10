# frozen_string_literal: true

require 'spec_helper'

describe User, :active_record do
  context 'with remember_me submodule' do
    before(:all) do
      MigrationHelper.migrate("#{Rails.root}/db/migrate/remember_me")
      described_class.reset_column_information
    end

    after(:all) do
      MigrationHelper.rollback("#{Rails.root}/db/migrate/remember_me")
    end

    let(:user) { create_new_user }

    describe 'loaded plugin configuration' do
      before(:all) do
        sorcery_reload!([:remember_me])
      end

      after do
        User.sorcery_config.reset!
      end

      it "allows configuration option 'remember_me_token_attribute_name'" do
        sorcery_model_property_set(:remember_me_token_attribute_name, :my_token)

        expect(User.sorcery_config.remember_me_token_attribute_name).to eq :my_token
      end

      it "allows configuration option 'remember_me_token_expires_at_attribute_name'" do
        sorcery_model_property_set(:remember_me_token_expires_at_attribute_name, :my_expires)

        expect(User.sorcery_config.remember_me_token_expires_at_attribute_name).to eq :my_expires
      end

      it "allows configuration option 'remember_me_token_persist_globally'" do
        sorcery_model_property_set(:remember_me_token_persist_globally, true)

        expect(User.sorcery_config.remember_me_token_persist_globally).to be true
      end

      specify { expect(user).to respond_to :remember_me! }

      specify { expect(user).to respond_to :forget_me! }

      specify { expect(user).to respond_to :force_forget_me! }

      it "sets an expiration based on 'remember_me_for' attribute" do
        sorcery_model_property_set(:remember_me_for, 2 * 60 * 60 * 24)

        ts = Time.current
        Timecop.freeze(ts) do
          user.remember_me!
        end

        expect(user.remember_me_token_expires_at.utc.to_s).to eq((ts + (2 * 60 * 60 * 24)).utc.to_s)
      end

      describe '#valid_remember_me_token?' do
        it 'is false without a token' do
          expect(user.valid_remember_me_token?).to be false
        end

        it 'is true until the token expires' do
          now = Time.current
          user.remember_me_token = 'abc123'
          user.remember_me_token_expires_at = now

          Timecop.freeze(now - 1) { expect(user.valid_remember_me_token?).to be true }
          Timecop.freeze(now) { expect(user.valid_remember_me_token?).to be false }
        end

        it 'is true when the token has no expiration' do
          user.remember_me_token = 'abc123'

          expect(user.valid_remember_me_token?).to be true
        end
      end

      context 'when not persisting globally' do
        before { sorcery_model_property_set(:remember_me_token_persist_globally, false) }

        it "generates a new token on 'remember_me!' when a token doesn't exist" do
          expect(user.remember_me_token).to be_nil
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil
        end

        it "generates a new token on 'remember_me!' when a token exists" do
          user.remember_me_token = 'abc123'
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil
          expect(user.remember_me_token).not_to eq('abc123')
        end

        it "deletes the token and expiration on 'forget_me!'" do
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil

          user.forget_me!

          expect(user.remember_me_token).to be_nil
          expect(user.remember_me_token_expires_at).to be_nil
        end

        it "deletes the token and expiration on 'force_forget_me!'" do
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil

          user.force_forget_me!

          expect(user.remember_me_token).to be_nil
          expect(user.remember_me_token_expires_at).to be_nil
        end
      end

      context 'when persisting globally' do
        before { sorcery_model_property_set(:remember_me_token_persist_globally, true) }

        it "generates a new token on 'remember_me!' when a token doesn't exist" do
          expect(user.remember_me_token).to be_nil
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil
        end

        it "keeps existing token on 'remember_me!' when a token exists" do
          user.remember_me_token = 'abc123'
          user.remember_me!

          expect(user.remember_me_token).to eq('abc123')
        end

        it "keeps an unexpired token on 'remember_me!'" do
          user.remember_me!

          expect { user.remember_me! }.not_to(change(user, :remember_me_token))
        end

        it "generates a new token on 'remember_me!' when the existing token has expired" do
          user.remember_me!
          user.remember_me_token_expires_at = 1.second.ago

          expect { user.remember_me! }.to change(user, :remember_me_token)
          expect(user.valid_remember_me_token?).to be true
        end

        it "keeps the token and expiration on 'forget_me!'" do
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil

          user.forget_me!

          expect(user.remember_me_token).not_to be_nil
          expect(user.remember_me_token_expires_at).not_to be_nil
        end

        it "deletes the token and expiration on 'force_forget_me!'" do
          user.remember_me!

          expect(user.remember_me_token).not_to be_nil

          user.force_forget_me!

          expect(user.remember_me_token).to be_nil
          expect(user.remember_me_token_expires_at).to be_nil
        end
      end

      it "allows configuration option 'remember_me_for'" do
        sorcery_model_property_set(:remember_me_for, 48 * 60 * 60)

        expect(User.sorcery_config.remember_me_for).to eq 48 * 60 * 60
      end

      it 'returns false for has_remember_me_token when no token is set' do
        expect(user.has_remember_me_token?).to be false
      end

      it 'returns true for has_remember_me_token after remember_me! is called' do
        user.remember_me!

        expect(user.has_remember_me_token?).to be true
      end

      it 'does not raise error when force_forget_me! is called with no token set' do
        expect { user.force_forget_me! }.not_to raise_error

        expect(user.remember_me_token).to be_nil
        expect(user.remember_me_token_expires_at).to be_nil
      end
    end
  end
end
