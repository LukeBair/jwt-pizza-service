const request = require('supertest');
// const { Role, DB } = require('../src/database/database.js');

const app = require('../src/service');

const testUser = { name: 'pizza diner', email: 'reg@test.com', password: 'a' };
let testUserAuthToken;

// async function createAdminUser() {
//     let user = { password: 'toomanysecrets', roles: [{ role: Role.Admin }] };
//     user.name = randomName();
//     user.email = user.name + '@admin.com';
//
//     user = await DB.addUser(user);
//     return { ...user, password: 'toomanysecrets' };
// }

beforeAll(async () => {
    testUser.email = Math.random().toString(36).substring(2, 12) + '@test.com';
    const registerRes = await request(app).post('/api/auth').send(testUser);
    testUserAuthToken = registerRes.body.token;
    expectValidJwt(testUserAuthToken);
});

test('login', async () => {
    const loginRes = await request(app).put('/api/auth').send(testUser);
    expect(loginRes.status).toBe(200);
    expectValidJwt(loginRes.body.token);

    const expectedUser = { ...testUser, roles: [{ role: 'diner' }] };
    delete expectedUser.password;
    expect(loginRes.body.user).toMatchObject(expectedUser);
});

function expectValidJwt(potentialJwt) {
    expect(potentialJwt).toMatch(/^[a-zA-Z0-9\-_]*\.[a-zA-Z0-9\-_]*\.[a-zA-Z0-9\-_]*$/);
}

test('login without a password fails', async () => {
    const noPassword = await request(app).put('/api/auth').send({ email: testUser.email });
    expect(noPassword.status).toBeGreaterThanOrEqual(400);
    expect(noPassword.body.token).toBeUndefined();

    const emptyPassword = await request(app).put('/api/auth').send({ email: testUser.email, password: '' });
    expect(emptyPassword.status).toBeGreaterThanOrEqual(400);
    expect(emptyPassword.body.token).toBeUndefined();
});

test('login with a wrong password fails', async () => {
    const res = await request(app).put('/api/auth').send({ email: testUser.email, password: 'wrong' });
    expect(res.status).toBe(404);
});

test('malformed tokens are not authenticated', async () => {
    for (const token of ['garbage', 'a.b', 'a..c', 'a.b.']) {
        const res = await request(app).get('/api/user/me').set('Authorization', `Bearer ${token}`);
        expect(res.status).toBe(401);
    }
});
