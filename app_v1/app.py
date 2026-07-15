from flask import Flask, jsonify

app = Flask(__name__)

@app.route('/')
def home():
    return "<h1>🔵 Blue Environment - Version 1.0.0</h1>", 200

@app.route('/health')
def health():
    return jsonify({"status": "healthy", "version": "1.0.0"}), 200

if __name__ == '__main__':

    app.run(host='0.0.0.0', port=5000)