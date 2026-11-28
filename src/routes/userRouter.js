const express = require('express');
const { asyncHandler } = require('../endpointHelper.js');
const { DB } = require('../database/database.js');
const { authRouter, setAuth } = require('./authRouter.js');
const verified = require('../verified');

const userRouter = express.Router();

userRouter.docs = [
    {
        method: 'DELETE',
        path: '/api/user/:userId',
        requiresAuth: true,
        description: 'Delete a user (admin only)',
        example: `curl -X DELETE localhost:3000/api/user/1 -H 'Authorization: Bearer tttttt'`,
        response: { message: 'user deleted' },
    },
    {
        method: 'GET',
        path: '/api/user?page=1&limit=10&name=*',
        requiresAuth: true,
        description: 'Gets a list of users',
        example: `curl -X GET localhost:3000/api/user -H 'Authorization: Bearer tttttt'`,
        response: {
            users: [
                {
                    id: 1,
                    name: '常用名字',
                    email: 'a@jwt.com',
                    roles: [{ role: 'admin' }],
                },
            ],
        },
    },
   {
    method: 'GET',
    path: '/api/user/me',
    requiresAuth: true,
    description: 'Get authenticated user',
    example: `curl -X GET localhost:3000/api/user/me -H 'Authorization: Bearer tttttt'`,
    response: { id: 1, name: '常用名字', email: 'a@jwt.com', roles: [{ role: 'admin' }] },
  },
  {
    method: 'PUT',
    path: '/api/user/:userId',
    requiresAuth: true,
    description: 'Update user',
    example: `curl -X PUT localhost:3000/api/user/1 -d '{"name":"常用名字", "email":"a@jwt.com", "password":"admin"}' -H 'Content-Type: application/json' -H 'Authorization: Bearer tttttt'`,
    response: { user: { id: 1, name: '常用名字', email: 'a@jwt.com', roles: [{ role: 'admin' }] }, token: 'tttttt' },
  },
];

// getUser
userRouter.get(
  '/me',
  authRouter.authenticateToken,
  asyncHandler(async (req, res) => {
    res.json(req.user);
  })
);

// updateUser
userRouter.put(
  '/:userId',
  authRouter.authenticateToken,
  asyncHandler(async (req, res) => {
    const { name, email, password } = req.body;
    const userId = Number(req.params.userId);
    const user = req.user;
    if (!verified.canUpdateUser(user, userId)) {
      return res.status(403).json({ message: 'unauthorized' });
    }

    const updatedUser = await DB.updateUser(userId, name, email, password);
    const auth = await setAuth(updatedUser);
    res.json({ user: updatedUser, token: auth });
  })
);

// deleteUser
userRouter.delete(
  '/:userId',
  authRouter.authenticateToken,
  asyncHandler(async (req, res) => {
    if (!verified.canDeleteUser(req.user)) {
      return res.status(403).json({ message: 'unauthorized' });
    }

    await DB.deleteUser(Number(req.params.userId));
    res.json({ message: 'user deleted' });
  })
);

// listUsers
userRouter.get(
    '/',
    authRouter.authenticateToken,
    asyncHandler(async (req, res) => {
        if (!verified.canListUsers(req.user)) {
            return res.status(403).json({ message: 'unauthorized' });
        }

        const page = verified.clampPage(req.query.page);
        const limit = verified.clampLimit(Number(req.query.limit) || undefined);
        const [users, more] = await DB.getUsers(page, limit, req.query.name || '*');
        res.json({ users, more });
    }),
);

module.exports = userRouter;
