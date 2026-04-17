# frozen_string_literal: true

require "csv"
require "faker"
require_relative "../demo_data"

namespace :fixtures do
  desc "Generate CSV fixture with test data (usage: rake fixtures:generate_csv[rows,error_percent])"
  task :generate_csv, %i[rows error_percent] => :environment do |_t, args|
    rows = args[:rows]&.to_i || 100
    error_percent = args[:error_percent].to_f

    if rows <= 0
      puts "Error: Number of rows must be greater than 0"
      exit 1
    end

    if error_percent.negative? || error_percent > 100
      puts "Error: Error percentage must be between 0 and 100"
      exit 1
    end

    # Generate campaign slugs from campaign names
    campaign_slugs = DemoData::CAMPAIGN_NAMES.map(&:parameterize)

    # Track used emails per campaign to ensure uniqueness
    used_emails = Hash.new { |hash, key| hash[key] = Set.new }

    # Stream CSV directly to STDOUT
    csv = CSV.new($stdout)

    # Write header
    csv << %w[campaign_slug first_name last_name email website_url commissions_total]

    # Generate and stream rows
    rows.times do
      # Determine if this row should have errors
      has_errors = rand(100) < error_percent

      csv << if has_errors
               generate_faulty_row(campaign_slugs, used_emails)
             else
               generate_valid_row(campaign_slugs, used_emails)
             end
    end
  end

  private

  def generate_unique_email(campaign_slug, used_emails)
    # Try to generate a unique email, retry if already used for this campaign
    max_attempts = 100
    max_attempts.times do
      email = Faker::Internet.email
      unless used_emails[campaign_slug].include?(email)
        used_emails[campaign_slug].add(email)
        return email
      end
    end

    # Fallback: generate email with timestamp to ensure uniqueness
    email = "#{Faker::Internet.username}+#{Time.now.to_i}#{rand(1000)}@example.com"
    used_emails[campaign_slug].add(email)
    email
  end

  def generate_valid_row(campaign_slugs, used_emails)
    campaign_slug = campaign_slugs.sample

    # Generate unique email for this campaign
    email = generate_unique_email(campaign_slug, used_emails)

    [
      campaign_slug,
      Faker::Name.first_name,
      Faker::Name.last_name,
      email,
      rand(100) < 30 ? "" : Faker::Internet.url, # 30% blank
      rand(100) < 20 ? "" : format("%.2f", rand(0.0..10_000.0)) # 20% blank
    ]
  end

  def generate_faulty_row(campaign_slugs, used_emails)
    row = generate_valid_row(campaign_slugs, used_emails)

    # Determine number of errors (1-3 random errors)
    num_errors = rand(1..3)

    # Randomly select which columns to make faulty
    error_columns = (0..5).to_a.sample(num_errors)

    error_columns.each do |col_index|
      case col_index
      when 0 # campaign_slug
        row[0] = generate_invalid_campaign_slug
      when 1 # first_name
        row[1] = rand(2).zero? ? "" : generate_invalid_name
      when 2 # last_name
        row[2] = rand(2).zero? ? "" : generate_invalid_name
      when 3 # email
        row[3] = rand(2).zero? ? "" : generate_invalid_email
      when 4 # website_url
        row[4] = generate_invalid_url
      when 5 # commissions_total
        row[5] = generate_invalid_commission
      end
    end

    row
  end

  def generate_invalid_campaign_slug
    [
      "non-existent-campaign",
      "invalid slug with spaces",
      "UPPERCASE-SLUG",
      "123-only-numbers",
      "campaign_with_underscores",
      ""
    ].sample
  end

  def generate_invalid_name
    [
      "123",
      "Name123!@#",
      '<script>alert("xss")</script>',
      "A" * 500
    ].sample
  end

  def generate_invalid_email
    [
      "notanemail",
      "missing@domain",
      "@nodomain.com",
      "no-at-sign.com",
      "double@@domain.com",
      "spaces in@email.com",
      "email@",
      "email@domain",
      "email@.com",
      ""
    ].sample
  end

  def generate_invalid_url
    [
      "not a url",
      "htp://wrongprotocol.com",
      "www.nodomain",
      "http://",
      "http://invalid domain.com",
      "javascript:alert(1)",
      "ftp://not-http.com",
      ""
    ].sample
  end

  def generate_invalid_commission
    [
      "-100.00",
      "-#{format('%.2f', rand(1.0..10_000.0))}",
      "not a number",
      "1,234.56",
      "$500.00",
      "999999999999999999999.99"
    ].sample
  end
end
