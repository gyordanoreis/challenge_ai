require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it "requires email" do
      user = described_class.new(password: "password123", password_confirmation: "password123")
      expect(user).not_to be_valid
      expect(user.errors[:email]).to include("can't be blank")
    end

    it "requires a password on create" do
      user = described_class.new(email: "u@example.com")
      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end

    it "rejects duplicate emails case-insensitively" do
      described_class.create!(email: "a@example.com", password: "password123", password_confirmation: "password123")
      dup = described_class.new(email: "A@EXAMPLE.COM", password: "otherpass12", password_confirmation: "otherpass12")
      expect(dup).not_to be_valid
      expect(dup.errors[:email]).to include("has already been taken")
    end
  end

  describe "#authenticate" do
    let(:user) do
      described_class.create!(email: "auth@example.com", password: "password123", password_confirmation: "password123")
    end

    it "returns the user for the correct password" do
      expect(user.authenticate("password123")).to eq(user)
    end

    it "returns false for the wrong password" do
      expect(user.authenticate("wrong")).to be(false)
    end
  end

  describe ".authenticate_by" do
    before do
      described_class.create!(email: "by@example.com", password: "password123", password_confirmation: "password123")
    end

    it "returns the user when credentials match" do
      found = described_class.authenticate_by(email: "by@example.com", password: "password123")
      expect(found).to be_a(described_class)
      expect(found.email).to eq("by@example.com")
    end

    it "returns nil when credentials do not match" do
      expect(described_class.authenticate_by(email: "by@example.com", password: "nope")).to be_nil
    end
  end
end
