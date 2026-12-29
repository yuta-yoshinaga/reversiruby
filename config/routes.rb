Rails.application.routes.draw do
	get    '/up',               to: 'rails/health#show'
	post   '/FrontController',  to: 'front_controller#post'
end
