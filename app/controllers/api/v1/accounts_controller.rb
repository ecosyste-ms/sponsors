class Api::V1::AccountsController < Api::V1::ApplicationController
  before_action :ensure_lowercase_id, only: [:show]

  def index
    if params[:active] == 'true'
      scope = Account.visible.has_sponsors_listing.where('active_sponsors_count > 0')
    else
      scope = Account.visible.has_sponsors_listing
    end
    scope = scope.search(params[:q])
    scope = scope.order('sponsors_count desc, updated_at DESC')
    @pagy, @accounts = pagy(scope)
  end

  def show
    @account = Account.visible.find_by_login(params[:id].downcase)
    if @account.nil?
      @account = Account.attempt_import_from_repos(params[:id].downcase)
      raise ActiveRecord::RecordNotFound if @account.nil?
    end
  end

  def sponsors
    if params[:active] == 'true'
      scope = Account.visible.where('active_sponsorships_count > 0')
    else
      scope = Account.visible.where('sponsorships_count > 0')
    end
    scope = scope.search(params[:q])
    scope = scope.order('active_sponsorships_count desc, sponsorships_count desc, updated_at DESC')
    @pagy, @accounts = pagy(scope)
    render :index
  end

  def sponsorships
    @account = Account.visible.find_by_login(params[:account_id].downcase)
    raise ActiveRecord::RecordNotFound unless @account
    scope = @account.sponsorships_as_maintainer.order('created_at DESC').includes(:maintainer, :funder)
    @pagy, @sponsorships = pagy(scope)
    render 'api/v1/sponsorships/index'
  end

  def account_sponsors
    @account = Account.visible.find_by_login(params[:account_id].downcase)
    raise ActiveRecord::RecordNotFound unless @account
    scope = @account.sponsorships_as_funder.order('created_at DESC').includes(:maintainer, :funder)
    @pagy, @sponsorships = pagy(scope)
    render 'api/v1/sponsorships/index'
  end

  def sponsor_logins
    logins = Account.visible.has_sponsors_listing.order('login').pluck(:login)
    render json: logins
  end
end
