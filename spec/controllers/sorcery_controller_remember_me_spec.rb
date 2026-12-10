# frozen_string_literal: true

require 'spec_helper'

describe SorceryController, type: :controller do
  let!(:user) { User.create!(username: 'test_user', email: 'test@example.com', password: 'password') }

  # ----------------- REMEMBER ME -----------------------
  context 'with remember me features' do
    before(:all) do
      MigrationHelper.migrate("#{Rails.root}/db/migrate/remember_me")

      sorcery_reload!([:remember_me])
    end

    after(:all) do
      MigrationHelper.rollback("#{Rails.root}/db/migrate/remember_me")
    end

    it 'sets cookie on remember_me!' do
      expect(User).to receive(:authenticate).with('bla@example.com', 'secret').and_yield(user, nil)
      expect(user).to receive(:remember_me!)

      post :test_login_with_remember, params: { email: 'bla@example.com', password: 'secret' }

      expect(cookies.signed['remember_me_token']).to eq assigns[:current_user].remember_me_token
    end

    it 'clears cookie on forget_me!' do
      request.cookies[:remember_me_token] = { value: 'asd54234dsfsd43534', expires: 3600 }
      get :test_logout_with_forget_me

      expect(response.cookies[:remember_me_token]).to be_nil
    end

    it 'clears cookie on force_forget_me!' do
      request.cookies[:remember_me_token] = { value: 'asd54234dsfsd43534', expires: 3600 }
      get :test_logout_with_force_forget_me

      expect(response.cookies[:remember_me_token]).to be_nil
    end

    it 'login(email,password,remember_me) logs user in and remembers' do
      expect(User).to receive(:authenticate).with('bla@example.com', 'secret', '1').and_yield(user, nil)
      expect(user).to receive(:remember_me!)
      expect(user).to receive(:remember_me_token).and_return('abracadabra').twice

      post :test_login_with_remember_in_login, params: { email: 'bla@example.com', password: 'secret', remember: '1' }

      expect(cookies.signed['remember_me_token']).not_to be_nil
      expect(cookies.signed['remember_me_token']).to eq assigns[:user].remember_me_token
    end

    it 'logout also calls forget_me!' do
      session[:user_id] = user.id.to_s
      expect(User.sorcery_adapter).to receive(:find_by_id).with(user.id.to_s).and_return(user)
      expect(user).to receive(:remember_me!)
      expect(user).to receive(:forget_me!)
      get :test_logout_with_remember

      expect(cookies['remember_me_token']).to be_nil
    end

    it 'logs user in from cookie' do
      session[:user_id] = user.id.to_s
      user.remember_me!

      controller.remember_me!
      controller.instance_eval do
        remove_instance_variable :@current_user
      end
      session[:user_id] = nil

      # The real token will be used to find the user from cookie
      get :test_login_from_cookie

      expect(assigns[:current_user]).to eq user
    end

    # Rails embeds the expiration in signed cookies and rejects them by itself once that time has passed.
    # Only the stored expiration is changed here, so that Sorcery's own check is what's being tested.
    context 'when the stored remember me token has expired but the cookie is still valid' do
      before do
        session[:user_id] = user.id.to_s
        controller.remember_me!
        controller.remove_instance_variable(:@current_user)
        session[:user_id] = nil
        user.update_column(:remember_me_token_expires_at, 1.second.ago)
      end

      after { sorcery_model_property_set(:remember_me_token_persist_globally, false) }

      it 'does not log user in from cookie' do
        get :test_login_from_cookie

        expect(assigns[:current_user]).to be_blank
        expect(session[:user_id]).to be_nil
      end

      it 'does not revive the cookie when the user is remembered again with a global token' do
        sorcery_model_property_set(:remember_me_token_persist_globally, true)
        user.reload.remember_me!
        get :test_login_from_cookie

        expect(assigns[:current_user]).to be_blank
        expect(session[:user_id]).to be_nil
      end
    end

    it 'doest not remember_me! when not asked to, even if third parameter is used' do
      post :test_login_with_remember_in_login, params: { email: 'bla@example.com', password: 'secret', remember: '0' }

      expect(cookies['remember_me_token']).to be_nil
    end

    it 'doest not remember_me! when not asked to' do
      post :test_login, params: { email: 'bla@example.com', password: 'secret' }
      expect(cookies['remember_me_token']).to be_nil
    end

    # --- login_user(user) ---
    specify { expect(@controller).to respond_to :auto_login }

    it 'auto_login(user) logs in an user instance without remembering' do
      session[:user_id] = nil
      controller.auto_login(user)
      get :test_login_from_cookie

      expect(assigns[:current_user]).to eq user
      expect(cookies['remember_me_token']).to be_nil
    end

    it 'auto_login(user, true) logs in an user instance with remembering' do
      session[:user_id] = nil
      expect(user).to receive(:remember_me!)
      controller.auto_login(user, true)

      get :test_login_from_cookie

      expect(assigns[:current_user]).to eq user
      expect(cookies['remember_me_token']).not_to be_nil
    end
  end
end
