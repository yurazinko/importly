# frozen_string_literal: true

FactoryBot.define do
  factory :campaign do
    slug { Faker::Marketing.unique.buzzwords.parameterize }
  end
end
