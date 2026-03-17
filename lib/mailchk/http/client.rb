require 'net/http'
require 'json'
require 'uri'

module Mailchk
  module Http
    class Client
      attr_reader :api_key, :base_url, :timeout

      def initialize(api_key, base_url: 'https://api.mailchk.io/v1', timeout: 30)
        raise ConfigurationError, "API key cannot be nil or empty" if api_key.nil? || api_key.strip.empty?
        
        @api_key = api_key.strip
        @base_url = base_url.chomp('/')
        @timeout = timeout
      end

      def get(path)
        make_request(:get, path)
      end

      def post(path, data = {})
        make_request(:post, path, data)
      end

      private

      def make_request(method, path, data = nil)
        uri = URI("#{base_url}#{path}")
        
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = uri.scheme == 'https'
        http.read_timeout = timeout
        http.open_timeout = timeout

        request = build_request(method, uri, data)
        
        begin
          response = http.request(request)
          handle_response(response)
        rescue Net::TimeoutError => e
          raise TimeoutError, "Request timed out: #{e.message}"
        rescue Net::HTTPError, SocketError => e
          raise ConnectionError, "Connection failed: #{e.message}"
        end
      end

      def build_request(method, uri, data)
        request_class = method == :get ? Net::HTTP::Get : Net::HTTP::Post
        request = request_class.new(uri)
        
        # Set headers
        request['Authorization'] = "Bearer #{api_key}"
        request['Content-Type'] = 'application/json'
        request['Accept'] = 'application/json'
        request['User-Agent'] = "mailchk-ruby/#{Mailchk::VERSION}"
        
        # Add data for POST requests
        if data && method == :post
          request.body = JSON.generate(data)
        end
        
        request
      end

      def handle_response(response)
        case response.code.to_i
        when 200..299
          parse_json_response(response.body)
        when 400
          raise ValidationError, parse_error_message(response.body), status_code: response.code.to_i
        when 401
          raise AuthenticationError, "Invalid API key", status_code: response.code.to_i
        when 429
          retry_after = response['Retry-After']&.to_i
          raise RateLimitError, "Rate limit exceeded", retry_after: retry_after, status_code: response.code.to_i
        when 500..599
          raise ServerError, "Server error: #{response.code}", status_code: response.code.to_i
        else
          raise Error, "HTTP #{response.code}: #{response.message}", status_code: response.code.to_i
        end
      end

      def parse_json_response(body)
        return {} if body.nil? || body.strip.empty?
        JSON.parse(body)
      rescue JSON::ParserError => e
        raise Error, "Invalid JSON response: #{e.message}"
      end

      def parse_error_message(body)
        data = parse_json_response(body)
        data['message'] || data['error'] || 'Unknown error'
      rescue
        'Unknown error'
      end
    end
  end
end