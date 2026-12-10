require 'test_helper'

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = create(:account, login: 'testuser')
    @account_with_sponsors = create(:account, :with_many_sponsors, login: 'popular-user')
    @account_without_listing = create(:account, :without_sponsors_listing, login: 'private-user')
  end

  test "should get index" do
    get accounts_path
    assert_response :success
    assert_select 'title', /Maintainers/i
  end

  test "should get index with kind filter" do
    org_account = create(:account, :organization, login: 'testorg')
    
    get accounts_path(kind: 'organization')
    assert_response :success
  end

  test "should search maintainers by login" do
    matching = create(:account, login: 'findable-maintainer')
    other = create(:account, login: 'unrelated-maintainer')

    get accounts_path(q: 'FINDABLE')

    assert_response :success
    assert_select 'a[href=?]', account_path(matching.login)
    assert_select 'a[href=?]', account_path(other.login), count: 0
    assert_select 'input[name=?][value=?]', 'q', 'FINDABLE'
  end

  test "maintainer search preserves other filters" do
    get accounts_path(q: 'test', active: 'true', kind: 'user')

    assert_response :success
    assert_select 'input[type=?][name=?][value=?]', 'hidden', 'active', 'true'
    assert_select 'input[type=?][name=?][value=?]', 'hidden', 'kind', 'user'
  end

  test "should get index with sort and order parameters" do
    get accounts_path(sort: 'sponsors_count', order: 'desc')
    assert_response :success
    
    get accounts_path(sort: 'sponsors_count', order: 'asc')
    assert_response :success
  end

  test "should show account" do
    get account_path(@account)
    assert_response :success
    assert_select 'title', /testuser/i
    assert_select 'ul.nav-tabs a[href=?]', reciprocity_path
    assert_select 'ul.nav-tabs a.nav-link.active', 0
  end

  test "should show account with mixed case login" do
    get account_path(@account.login.upcase)
    assert_response :redirect
    assert_redirected_to account_path(@account.login.downcase)
  end

  test "should return 404 for non-existent account" do
    get account_path('nonexistent-user')
    assert_response :not_found
  end

  test "should not show a hidden account" do
    hidden_account = create(:account, :hidden, login: 'hidden-user')

    get account_path(hidden_account)

    assert_response :not_found
  end

  test "should get sponsors page" do
    funder = create(:account, login: 'sponsor')
    create(:sponsorship, funder: funder, maintainer: @account)
    
    get sponsors_path
    assert_response :success
  end

  test "should get sponsors page with filters" do
    org_account = create(:account, :organization, login: 'sponsor-org')
    create(:sponsorship, funder: org_account, maintainer: @account)
    
    get sponsors_path(kind: 'organization')
    assert_response :success
  end

  test "should search sponsors by login" do
    matching = create(:account, login: 'findable-funder')
    other = create(:account, login: 'unrelated-funder')

    get sponsors_path(q: 'findable')

    assert_response :success
    assert_select 'a[href=?]', account_path(matching.login)
    assert_select 'a[href=?]', account_path(other.login), count: 0
  end

  test "should get sponsors page with sort parameters" do
    get sponsors_path(sort: 'active_sponsorships_count', order: 'desc')
    assert_response :success
  end

  test "should filter sponsors by active status" do
    active_sponsor = create(:account, login: 'active-sponsor')
    inactive_sponsor = create(:account, login: 'inactive-sponsor')
    maintainer = create(:account, login: 'maintainer')

    create(:sponsorship, funder: active_sponsor, maintainer: maintainer, status: 'active')
    create(:sponsorship, :inactive, funder: inactive_sponsor, maintainer: maintainer)

    active_sponsor.update(active_sponsorships_count: 1, sponsorships_count: 1)
    inactive_sponsor.update(active_sponsorships_count: 0, sponsorships_count: 1)

    get sponsors_path(active: 'true')
    assert_response :success
  end

  test "should show all sponsors without active filter" do
    active_sponsor = create(:account, login: 'active-sponsor')
    inactive_sponsor = create(:account, login: 'inactive-sponsor')
    maintainer = create(:account, login: 'maintainer')

    create(:sponsorship, funder: active_sponsor, maintainer: maintainer, status: 'active')
    create(:sponsorship, :inactive, funder: inactive_sponsor, maintainer: maintainer)

    active_sponsor.update(active_sponsorships_count: 1, sponsorships_count: 1)
    inactive_sponsor.update(active_sponsorships_count: 0, sponsorships_count: 1)

    get sponsors_path
    assert_response :success
  end

  test "should get charts page" do
    WebMock.stub_request(:get, "https://packages.ecosyste.ms/api/v1/packages/critical")
      .with(query: hash_including({}))
      .to_return(status: 200, body: "[]", headers: { 'Content-Type' => 'application/json' })
    
    get charts_path
    assert_response :success
    assert_select 'title', /Ecosyste.ms: Sponsors/
  end

  test "should get sponsor_charts page" do
    get sponsor_charts_path
    assert_response :success
    assert_select 'title', /Ecosyste.ms: Sponsors/
  end

  test "index should only show accounts with sponsors listing" do
    get accounts_path
    assert_response :success

    # Should include accounts with sponsors listing
    assert_select 'body', text: /#{@account.login}/
    assert_select 'body', text: /#{@account_with_sponsors.login}/
  end

  test "index should not show hidden accounts" do
    hidden_account = create(:account, :hidden, login: 'hidden-user')

    get accounts_path

    assert_response :success
    assert_select 'body', text: /#{hidden_account.login}/, count: 0
  end

  test "should filter maintainers by active status" do
    active_maintainer = create(:account, login: 'active-maintainer', has_sponsors_listing: true)
    inactive_maintainer = create(:account, login: 'inactive-maintainer', has_sponsors_listing: true)
    sponsor = create(:account, login: 'sponsor')

    create(:sponsorship, funder: sponsor, maintainer: active_maintainer, status: 'active')
    create(:sponsorship, :inactive, funder: sponsor, maintainer: inactive_maintainer)

    active_maintainer.update(active_sponsors_count: 1, sponsors_count: 1)
    inactive_maintainer.update(active_sponsors_count: 0, sponsors_count: 1)

    get accounts_path(active: 'true')
    assert_response :success
  end

  test "should show all maintainers without active filter" do
    active_maintainer = create(:account, login: 'active-maintainer', has_sponsors_listing: true)
    inactive_maintainer = create(:account, login: 'inactive-maintainer', has_sponsors_listing: true)
    sponsor = create(:account, login: 'sponsor')

    create(:sponsorship, funder: sponsor, maintainer: active_maintainer, status: 'active')
    create(:sponsorship, :inactive, funder: sponsor, maintainer: inactive_maintainer)

    active_maintainer.update(active_sponsors_count: 1, sponsors_count: 1)
    inactive_maintainer.update(active_sponsors_count: 0, sponsors_count: 1)

    get accounts_path
    assert_response :success
  end

  test "page title should reflect active filter for maintainers" do
    get accounts_path(active: 'true')
    assert_response :success
    assert_select 'title', /Active Maintainers/
  end

  test "page title should reflect kind filter for maintainers" do
    get accounts_path(kind: 'organization')
    assert_response :success
    assert_select 'title', /Organization Maintainers/
  end

  test "page title should reflect combined filters for maintainers" do
    get accounts_path(active: 'true', kind: 'user')
    assert_response :success
    assert_select 'title', /Active User Maintainers/
  end

  test "page title should reflect active filter for sponsors" do
    get sponsors_path(active: 'true')
    assert_response :success
    assert_select 'title', /Active Sponsors/
  end

  test "page title should reflect kind filter for sponsors" do
    get sponsors_path(kind: 'organization')
    assert_response :success
    assert_select 'title', /Organization Sponsors/
  end

  test "page title should reflect combined filters for sponsors" do
    get sponsors_path(active: 'true', kind: 'user')
    assert_response :success
    assert_select 'title', /Active User Sponsors/
  end

  test "should get reciprocity page" do
    alice = create(:account, login: 'alice')
    bob = create(:account, login: 'bob')
    carol = create(:account, login: 'carol')
    create(:sponsorship, funder: alice, maintainer: bob)
    create(:sponsorship, funder: bob, maintainer: alice)
    create(:sponsorship, funder: alice, maintainer: carol)
    create(:sponsorship, funder: carol, maintainer: bob)

    get reciprocity_path
    assert_response :success
    assert_select 'title', /Reciprocal Sponsorships/
    assert_select 'a[href=?]', account_path('alice')
    assert_select 'a[href=?]', account_path('bob')
    assert_select 'ul.nav-tabs a.nav-link.active', 1
    assert_select 'ul.nav-tabs a.nav-link.active[href=?]', reciprocity_path
  end

  test "reciprocity page renders with no reciprocal sponsorships" do
    get reciprocity_path
    assert_response :success
  end

  test "show page lists mutual accounts and cluster" do
    alice = create(:account, login: 'alice')
    bob = create(:account, login: 'bob')
    carol = create(:account, login: 'carol')
    create(:sponsorship, funder: alice, maintainer: bob)
    create(:sponsorship, funder: bob, maintainer: alice)
    create(:sponsorship, funder: bob, maintainer: carol)
    create(:sponsorship, funder: carol, maintainer: alice)

    get account_path(alice)
    assert_response :success
    assert_select 'h5', 'Sponsoring Each Other'
    assert_select 'h5', 'Sponsorship Cluster'
  end
end
