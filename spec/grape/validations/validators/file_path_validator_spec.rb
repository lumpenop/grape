# frozen_string_literal: true

describe Grape::Validations::Validators::FilePathValidator do
  let(:app) do
    Class.new(Grape::API) do
      default_format :json

      params do
        optional :path, file_path: true
      end
      get do
      end

      params do
        optional :path, file_path: true
      end
      get :echo do
        { path: params[:path] }
      end

      params do
        optional :paths, type: Array[String], file_path: true
      end
      get :list do
      end

      params do
        optional :path, file_path: true
      end
      post do
      end

      params do
        requires :name, file_path: true
      end
      get 'files/*name' do
      end

      params do
        optional :path, allow_blank: false, file_path: true
      end
      get :not_blank do
      end

      params do
        optional :path, file_path: { value: true, message: 'must stay in uploads' }
      end
      get :custom_message do
      end

      params do
        optional :path, file_path: false
      end
      get :disabled do
      end
    end
  end

  [
    'report.pdf',
    'docs/report.pdf',
    'docs/',
    'docs//report.pdf',
    '.hidden',
    '..hidden',
    'report..pdf',
    '...',
    'café.pdf',
    '100%.pdf',
    'annual%20report.pdf',
    '%2e%2ehidden'
  ].each do |path|
    it "accepts #{path.inspect}" do
      get('/', path:)
      expect(last_response.status).to eq(200)
    end
  end

  {
    'an absolute path' => '/etc/passwd',
    'a path from a backslash' => '\\\\server\\share',
    'a parent directory' => '..',
    'the directory itself' => '.',
    'a leading .. segment' => '../secrets',
    'a .. segment in the middle' => 'docs/../../secrets',
    'a trailing .. segment' => 'docs/..',
    'a leading . segment' => './report.pdf',
    'a . segment in the middle' => 'docs/./report.pdf',
    'a .. segment after a backslash' => '..\\secrets',
    'backslash separators' => 'docs\\..\\..\\secrets',
    'a newline' => "report\n.pdf",
    'a NUL byte' => "report\0.pdf",
    'a tab' => "report\t.pdf",
    'a .. segment once decoded' => '%2e%2e%2fsecrets',
    'a .. segment decoded twice' => '%252e%252e%252fsecrets',
    'an encoded separator after ..' => '..%2fsecrets',
    'an encoded backslash after ..' => '..%5csecrets',
    'an absolute path once decoded' => '%2fetc%2fpasswd',
    'a NUL byte once decoded' => 'report%00.pdf'
  }.each do |description, path|
    it "refuses #{description}" do
      get('/', path:)
      expect(last_response.status).to eq(400)
      expect(last_response.body).to eq('{"error":"path is not a valid relative path"}')
    end
  end

  it 'leaves the path as it was sent' do
    get '/echo', path: 'annual%20report.pdf'
    expect(last_response.status).to eq(200)
    expect(last_response.body).to eq('{"path":"annual%20report.pdf"}')
  end

  it 'accepts null' do
    get '/', path: nil
    expect(last_response.status).to eq(200)
  end

  it 'accepts an empty path' do
    get '/', path: ''
    expect(last_response.status).to eq(200)
  end

  it 'refuses an empty path with allow_blank: false' do
    get '/not_blank', path: ''
    expect(last_response.status).to eq(400)
    expect(last_response.body).to eq('{"error":"path is empty"}')
  end

  describe 'a path holding an invalid byte' do
    it 'accepts one that stays inside' do
      get '/', path: "\xFFreport.pdf"
      expect(last_response.status).to eq(200)
    end

    it 'refuses one with a .. segment' do
      get '/', path: "\xFF/../secrets"
      expect(last_response.status).to eq(400)
    end

    it 'refuses one with a .. segment once decoded' do
      get '/', path: "\xFF%2f%2e%2e%2fsecrets"
      expect(last_response.status).to eq(400)
    end
  end

  describe 'an Array of paths' do
    it 'accepts paths that all stay inside' do
      get '/list', paths: ['report.pdf', 'docs/report.pdf']
      expect(last_response.status).to eq(200)
    end

    it 'refuses one that does not' do
      get '/list', paths: ['report.pdf', '../secrets']
      expect(last_response.status).to eq(400)
      expect(last_response.body).to eq('{"error":"paths is not a valid relative path"}')
    end
  end

  describe 'a value that is not a String' do
    it 'refuses a Hash' do
      post '/', { path: { name: 'report.pdf' } }.to_json, 'CONTENT_TYPE' => 'application/json'
      expect(last_response.status).to eq(400)
      expect(last_response.body).to eq('{"error":"path is not a valid relative path"}')
    end

    it 'refuses an Integer' do
      post '/', { path: 1 }.to_json, 'CONTENT_TYPE' => 'application/json'
      expect(last_response.status).to eq(400)
    end
  end

  describe 'a route param' do
    it 'accepts a path that stays inside' do
      get '/files/docs/report'
      expect(last_response.status).to eq(200)
    end

    it 'refuses an encoded .. segment' do
      get '/files/..%2fsecrets'
      expect(last_response.status).to eq(400)
      expect(last_response.body).to eq('{"error":"name is not a valid relative path"}')
    end
  end

  it 'answers with a custom message' do
    get '/custom_message', path: '../secrets'
    expect(last_response.status).to eq(400)
    expect(last_response.body).to eq('{"error":"path must stay in uploads"}')
  end

  it 'checks nothing when false' do
    get '/disabled', path: '../secrets'
    expect(last_response.status).to eq(200)
  end

  it 'raises on an option other than true or false' do
    option = { allow_absolute: true }
    expect do
      Class.new(Grape::API) do
        params do
          optional :path, file_path: option
        end
      end
    end.to raise_error(ArgumentError, "file_path takes true or false, not `#{option.inspect}`")
  end
end
