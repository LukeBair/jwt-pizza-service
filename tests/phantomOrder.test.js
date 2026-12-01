// Replays the TLC counterexample for NoPhantomOrders (tla/OrderFlow.tla)
// against the real service: the factory rejects the order, the diner gets a
// 500, and the order still shows up in their order history.
const request = require('supertest');
const { Role, DB } = require('../src/database/database.js');
const app = require('../src/service');

let dinerToken;
let adminToken;

beforeAll(async () => {
    const diner = { name: 'phantom diner', email: Math.random().toString(36).substring(2, 12) + '@test.com', password: 'a' };
    dinerToken = (await request(app).post('/api/auth').send(diner)).body.token;

    const name = Math.random().toString(36).substring(2, 12);
    await DB.addUser({ name, email: name + '@admin.com', password: 'toomanysecrets', roles: [{ role: Role.Admin }] });
    adminToken = (await request(app).put('/api/auth').send({ email: name + '@admin.com', password: 'toomanysecrets' })).body.token;
});

afterEach(() => jest.restoreAllMocks());

test('a factory failure leaves a phantom order in the diner history', async () => {
    const franchise = await request(app)
        .post('/api/franchise')
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ name: 'Phantom ' + Math.random().toString(36).substring(2, 12), admins: [] });
    const store = await request(app)
        .post(`/api/franchise/${franchise.body.id}/store`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ name: 'Phantom Store' });
    const menu = await request(app)
        .put('/api/order/menu')
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ title: 'Phantom Pizza', description: 'never made', image: 'pizza1.png', price: 0.5 });
    const item = menu.body.filter((m) => m.title === 'Phantom Pizza').at(-1);

    const before = (await request(app).get('/api/order').set('Authorization', `Bearer ${dinerToken}`)).body.orders.length;

    // TLC step: FactoryFails. The pizza factory answers non-OK.
    jest.spyOn(global, 'fetch').mockResolvedValue({
        ok: false,
        status: 500,
        json: async () => ({ message: 'factory down', reportUrl: 'n/a' }),
    });

    try {
        const res = await request(app)
            .post('/api/order')
            .set('Authorization', `Bearer ${dinerToken}`)
            .send({ franchiseId: franchise.body.id, storeId: store.body.id, items: [{ menuId: item.id, description: item.description, price: item.price }] });
        expect(res.status).toBe(500);
        expect(res.body.message).toBe('Failed to fulfill order at factory');

        jest.restoreAllMocks();
        const after = (await request(app).get('/api/order').set('Authorization', `Bearer ${dinerToken}`)).body.orders.length;

        // NoPhantomOrders says this should be `before`. On this code it is before + 1.
        console.log(`orders before: ${before}, after failed order: ${after}`);
        expect(after).toBe(before + 1);
    } finally {
        await request(app).delete(`/api/franchise/${franchise.body.id}`).set('Authorization', `Bearer ${adminToken}`);
    }
});
