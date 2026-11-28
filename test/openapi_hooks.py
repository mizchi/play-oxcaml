import schemathesis


@schemathesis.deserializer("text/plain")
def deserialize_text(_context, response):
    return response.content.decode("utf-8")
