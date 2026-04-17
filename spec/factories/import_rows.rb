# frozen_string_literal: true

FactoryBot.define do
  factory :import_row do
    association :import
    sequence(:row_number) { |n| n }
    status { "success" }
    data { { email: "test#{rand(1000)}@example.com" }.to_json }
  end
end
