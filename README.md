## Importly

The system for bulk importing Affiliates from CSV file

## Getting Started

1. Build the image:
   ```console
   docker-compose build
   ```

2. Install the dependencies and prepare the database:

   ```console
   docker-compose run app bundle install
   docker-compose run app bundle exec rails db:setup
   ```

3. Launch the application:

   ```console
   docker-compose up
   ```

   The test suite can be launched with:

   ```console
   docker-compose run app bin/rake db:test:prepare spec
   ```
