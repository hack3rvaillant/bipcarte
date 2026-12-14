module AuthenticationHelper
  TEST_PASSWORD = "password123"

  def sign_in_as(user = users(:admin), password: TEST_PASSWORD)
    post admin_login_path, params: { email_address: user.email_address, password: password }
  end
end
