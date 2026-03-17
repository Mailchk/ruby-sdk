require 'net/http'
require 'json'
require 'uri'

module Mailchk
  module Http
    class Client
      attr_reader :api_key, :base_url, :timeout

      def initialize(api_key, base_url: 'https://api.mailchk.io/v1', timeout: 30)
        raise ConfigurationError, "API key cannot be nil or empty" if api_key.nil? || api_key.to_s.strip.empty?

        @api_key  = api_key.strip
        @base_url = base_url.chomp('/')
        @timeout  = timeout
      end

      def get(path, params = {})
        make_request(:get, path, nil, params)
      end

      def post(path, data = {})
        make_request(:post, path, data)
      end

      private

      def make_request(method, path, data = nil, params = {})
        uri = URI("#{base_url}#{path}")
        uri.query = URI.encode_www_form(params) if params && !params.empty?

        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl     = uri.scheme == 'https'
        http.read_timeout = timeout
        http.open_timeout = timeout

        request = build_request(method, uri, data)

        begin
          response = http.request(request)
          handle_response(response)
        rescue Net::ReadTimeout, Net::OpenTimeout => e
          raise TimeoutError, "Request timed out: #{e.message}"
        rescue Net::HTTPError, SocketError => e
          raise ConnectionError, "Connection failed: #{e.message}"
        end
      end

      def build_request(method, uri, data)
        request_class = method == :get ? Net::HTTP::Get : Net::HTTP::Post
        request = request_class.new(uri)

        request['X-API-Key']     = api_key
        request['Content-Type']  = 'application/json'
        request['Accept']        = 'application/json'
        request['User-Agent']    = "mailchk-ruby/#{Mailchk::VERSION}"

        request.body = JSON.generate(data) if data && method == :post

        request
      end

      def handle_response(response)
        case response.code.to_i
        when 200..299
          parse_json_response(response.body)
        when 400
          error_data = safe_parse_json(response.body)
          message    = error_data['message'] || error_data['error'] || 'Validation error'
          code       = error_data['code']
          raise ValidationException.new(message, code: code, status_code: 400)
        when 401
          raise AuthenticationException.new("Invalid API key", status_code: 401)
        when 429
          retry_after = response['Retry-After']&.to_i
          raise RateLimitException.new("Rate limit exceeded", retry_after: retry_after, status_code: 429)
        when 500..599
          raise ApiException.new("Server error: #{response.code}", status_code: response.code.to_i)
        else
          raise MailchkException.new("HTTP #{response.code}: #{response.message}", status_code: response.code.to_i)
        end
      end

      def parse_json_response(body)
        return {} if body.nil? || body.strip.empty?

        JSON.parse(body)
      rescue JSON::ParserError => e
        raise MailchkException, "Invalid JSON response: #{e.message}"
      end

      def safe_parse_json(body)
        parse_json_response(body)
      rescue MailchkException
        {}
      end
    end
  end
end
