Rails.application.routes.draw do
	get    '/up',               to: 'rails/health#show'
	get    '/version',          to: 'version#show'
	post   '/FrontController',  to: 'front_controller#post'
end
