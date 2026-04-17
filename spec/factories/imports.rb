# frozen_string_literal: true

FactoryBot.define do
  factory :import do
    filename { "test.csv" }
    status { "pending" }
  end
end
