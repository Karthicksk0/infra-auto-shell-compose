const express = require('express');
const { createClient } = require('redis');


const app = express();
const port = 3000;


const redisHost = process.env.REDIS_HOST || 'localhost';
const redisPort = process.env.REDIS_PORT || 6379;


const redisClient = createClient({ url: `redis://${redisHost}:${redisPort}` });
redisClient.connect().catch((err) => console.error('Redis connect error', err));


app.get('/', async (req, res) => {
try {
const hits = await redisClient.incr('hits');
res.send(`Hello from sample app! Hits: ${hits}`);
} catch (err) {
res.status(500).send('Error connecting to Redis');
}
});


app.get('/health', (req, res) => res.json({ status: 'ok' }));


app.listen(port, () => console.log(`App listening on ${port}`));
